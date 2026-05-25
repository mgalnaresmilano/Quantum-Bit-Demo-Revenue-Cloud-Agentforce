/**
 * Servicio invocado desde OpportunityCloseWonToContractTrigger.
 *
 * Cuando una Opportunity pasa a Closed Won:
 *   1) Crea un Contract con record type "ContractLifecycleManagement",
 *      enlazado a la Opp via SourceOpportunityId (alimenta la related list
 *      "Contracts" de la Opportunity y replica lo que hace el botón estándar
 *      "Create Contract").
 *   2) Pre-rellena StartDate=hoy y ContractTerm=12 meses.
 *      La plataforma calcula EndDate = StartDate + ContractTerm automáticamente.
 *   3) Encola un Queueable que crea un ContractDocumentVersion con
 *      DocumentTemplate por defecto "FeedzaiMSA" y CreationProcessType='Generate',
 *      lo que dispara la generación del .docx server-side igual que el botón
 *      "Generate" del Contract.
 *
 * Routing por Opportunity:
 *   Cada Opp se mapea a un DocumentTemplate via TEMPLATE_BY_OPP_ID. Si la Opp
 *   no aparece en el mapa, se usa DEFAULT_TEMPLATE_NAME ("FeedzaiMSA"). Esto
 *   permite que una opp concreta (p.ej. QuantumBit Complete Solution) genere
 *   un contrato con la plantilla QuantumBitMSA sin afectar al resto.
 *
 * Bulk-safe e idempotente: nunca crea un segundo contrato si ya existe uno
 * vinculado vía SourceOpportunityId para esa Opportunity. Los contratos se
 * agrupan por template antes de encolar, así cada Queueable resuelve una
 * sola plantilla en su SOQL inicial.
 */
public with sharing class OpportunityToContractService {

    @TestVisible
    private static final String CONTRACT_RT_DEVELOPER_NAME =
        'ContractLifecycleManagement';

    @TestVisible
    private static final String DEFAULT_TEMPLATE_NAME = 'FeedzaiMSA';

    /**
     * Mapa Opportunity.Id -> nombre de DocumentTemplate. Las opps que no
     * aparezcan aquí caerán en DEFAULT_TEMPLATE_NAME.
     *
     * Marcado @TestVisible para que el test pueda inyectar entradas sin
     * depender de Ids reales de la org.
     */
    @TestVisible
    private static Map<Id, String> TEMPLATE_BY_OPP_ID = new Map<Id, String>{
        // QuantumBit Complete Solution (Acme) — usa plantilla QuantumBitMSA
        '006g8000002mqnxAAA' => 'QuantumBitMSA'
    };

    @TestVisible
    private static final Integer DEFAULT_TERM_MONTHS = 12;

    @TestVisible
    private static final String CONTRACT_DEFAULT_STATUS = 'Draft';

    /**
     * Procesa Opportunities recién pasadas a Closed Won.
     * Las que ya tengan un Contract vinculado son ignoradas.
     */
    public static void handleClosedWon(List<Opportunity> closedWonOpps) {
        if (closedWonOpps == null || closedWonOpps.isEmpty()) {
            return;
        }

        Set<Id> oppIds = new Set<Id>();
        for (Opportunity opp : closedWonOpps) {
            if (opp.AccountId != null) {
                oppIds.add(opp.Id);
            }
        }
        if (oppIds.isEmpty()) {
            return;
        }

        Set<Id> oppsWithExistingContract = new Set<Id>();
        for (Contract existing : [
            SELECT SourceOpportunityId
            FROM Contract
            WHERE SourceOpportunityId IN :oppIds
        ]) {
            oppsWithExistingContract.add(existing.SourceOpportunityId);
        }

        Id contractRtId = getContractRecordTypeId();
        if (contractRtId == null) {
            System.debug(LoggingLevel.WARN,
                'OpportunityToContractService: Record Type ' +
                CONTRACT_RT_DEVELOPER_NAME + ' not found on Contract — abort.');
            return;
        }

        Date today = Date.today();
        List<Contract> toInsert = new List<Contract>();
        Map<Integer, Id> idxToOpp = new Map<Integer, Id>();
        for (Opportunity opp : closedWonOpps) {
            if (opp.AccountId == null) {
                continue;
            }
            if (oppsWithExistingContract.contains(opp.Id)) {
                continue;
            }
            idxToOpp.put(toInsert.size(), opp.Id);
            toInsert.add(new Contract(
                AccountId           = opp.AccountId,
                SourceOpportunityId = opp.Id,
                RecordTypeId        = contractRtId,
                Status              = CONTRACT_DEFAULT_STATUS,
                StartDate           = today,
                ContractTerm        = DEFAULT_TERM_MONTHS
            ));
        }

        if (toInsert.isEmpty()) {
            return;
        }

        insert toInsert;

        // Agrupamos los nuevos contratos por nombre de plantilla resuelto
        // desde la Opp original. Una sola SOQL resuelve todos los Ids de
        // template; después encolamos UN Queueable por template.
        Map<String, Set<Id>> contractsByTemplateName = new Map<String, Set<Id>>();
        for (Integer i = 0; i < toInsert.size(); i++) {
            Id oppId = idxToOpp.get(i);
            String tplName = resolveTemplateName(oppId);
            if (!contractsByTemplateName.containsKey(tplName)) {
                contractsByTemplateName.put(tplName, new Set<Id>());
            }
            contractsByTemplateName.get(tplName).add(toInsert[i].Id);
        }

        Map<String, Id> templateIdByName = lookupTemplateIds(contractsByTemplateName.keySet());

        for (String tplName : contractsByTemplateName.keySet()) {
            Id templateId = templateIdByName.get(tplName);
            if (templateId == null) {
                System.debug(LoggingLevel.WARN,
                    'OpportunityToContractService: DocumentTemplate "' +
                    tplName + '" not found — contracts created without ' +
                    'document generation. The user can click "Generate" manually.');
                continue;
            }
            // Async: la generación del .docx hace I/O server-side y no debería
            // ocurrir en la misma transacción que el INSERT del Contract.
            System.enqueueJob(
                new GenerateContractDocumentQueueable(
                    contractsByTemplateName.get(tplName),
                    templateId,
                    tplName
                )
            );
        }
    }

    /**
     * Resuelve el nombre del DocumentTemplate a usar para una Opp concreta.
     * Devuelve la entrada de TEMPLATE_BY_OPP_ID si existe; en caso contrario
     * DEFAULT_TEMPLATE_NAME.
     */
    @TestVisible
    private static String resolveTemplateName(Id oppId) {
        if (oppId != null && TEMPLATE_BY_OPP_ID.containsKey(oppId)) {
            return TEMPLATE_BY_OPP_ID.get(oppId);
        }
        return DEFAULT_TEMPLATE_NAME;
    }

    @TestVisible
    private static Id getContractRecordTypeId() {
        Map<String, Schema.RecordTypeInfo> byDevName =
            Schema.SObjectType.Contract.getRecordTypeInfosByDeveloperName();
        Schema.RecordTypeInfo info = byDevName.get(CONTRACT_RT_DEVELOPER_NAME);
        return info == null ? null : info.getRecordTypeId();
    }

    /**
     * Devuelve un mapa Name -> Id para los DocumentTemplate activos que
     * coincidan con el set de nombres. Nombres no encontrados quedan fuera.
     */
    @TestVisible
    private static Map<String, Id> lookupTemplateIds(Set<String> templateNames) {
        Map<String, Id> result = new Map<String, Id>();
        if (templateNames == null || templateNames.isEmpty()) {
            return result;
        }
        for (DocumentTemplate tpl : [
            SELECT Id, Name FROM DocumentTemplate
            WHERE Name IN :templateNames
              AND IsActive = true
            ORDER BY CreatedDate DESC
        ]) {
            // Si hay varios activos con el mismo Name, nos quedamos con el
            // más reciente (primer match por el ORDER BY DESC).
            if (!result.containsKey(tpl.Name)) {
                result.put(tpl.Name, tpl.Id);
            }
        }
        return result;
    }
}
