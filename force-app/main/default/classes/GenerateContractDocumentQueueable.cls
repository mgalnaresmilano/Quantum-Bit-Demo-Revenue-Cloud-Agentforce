/**
 * Genera el documento del Contract con la plantilla indicada (por defecto
 * "FeedzaiMSA") siguiendo el mismo flujo que el botón "Generate Document"
 * del wizard "Generate Contract" de Salesforce Contracts (la pestaña
 * Documents del Contract):
 *
 *   1) INSERT ContractDocumentVersion (placeholder)
 *        - Status              = 'Active'
 *        - CreationProcessType = 'Generate'
 *        - VersionNumber       = 1
 *        - ContractId          = <new contract>
 *        - DocumentTemplateId  = <template>
 *
 *   2) INSERT DocumentGenerationProcess
 *        - Type                       = 'GenerateAndConvert'
 *        - DocumentInputType          = 'DocumentTemplate'
 *        - DocumentTemplateId         = <template>
 *        - DocGenApiVersionType       = 'Advanced'
 *        - DocGenAdditionalInputType  = 'ContextService'
 *        - DocGenAdditionalInput      = <Contract Id>   (root del context)
 *        - SourceObjectId             = <CDV Id>        ← clave
 *        - RequestText                = JSON con title
 *
 * El motor server-side procesa el DGP, ejecuta el DocumentTemplate, resuelve
 * los tokens via ContextService y, gracias a SourceObjectId, enlaza el
 * .docx + .pdf resultantes al ContractDocumentVersion. Eso hace que la
 * pestaña Documents del Contract los muestre — exactamente igual que si el
 * usuario hubiera hecho click en "Generate Document" en la UI.
 *
 * Idempotencia: el Name del CDV es "<Account>_<templateName>". Si ya existe
 * un CDV (Draft o Active) con ese template+contract, no se crea otro.
 */
public with sharing class GenerateContractDocumentQueueable implements Queueable {

    @TestVisible
    private static final String FALLBACK_TEMPLATE_NAME = 'FeedzaiMSA';

    private final Set<Id> contractIds;
    private final Id documentTemplateId;
    private final String templateName;

    /**
     * Constructor retro-compatible: sin templateName explícito asume el
     * default histórico ("FeedzaiMSA") para el sufijo del CDV.Name.
     */
    public GenerateContractDocumentQueueable(Set<Id> contractIds, Id templateId) {
        this(contractIds, templateId, FALLBACK_TEMPLATE_NAME);
    }

    public GenerateContractDocumentQueueable(Set<Id> contractIds, Id templateId, String templateName) {
        this.contractIds = contractIds;
        this.documentTemplateId = templateId;
        this.templateName = (templateName == null || templateName.length() == 0)
            ? FALLBACK_TEMPLATE_NAME
            : templateName;
    }

    public void execute(QueueableContext qc) {
        if (contractIds == null || contractIds.isEmpty() || documentTemplateId == null) {
            return;
        }

        Map<Id, Contract> contractById = new Map<Id, Contract>([
            SELECT Id, ContractNumber, Account.Name
            FROM Contract
            WHERE Id IN :contractIds
        ]);

        // Idempotencia: ya existe CDV (Draft o Active) para este template+contract.
        Set<Id> alreadyHasCdv = new Set<Id>();
        for (ContractDocumentVersion existing : [
            SELECT ContractId
            FROM ContractDocumentVersion
            WHERE ContractId IN :contractIds
              AND DocumentTemplateId = :documentTemplateId
              AND CreationProcessType = 'Generate'
              AND Status IN ('Draft', 'Active')
        ]) {
            alreadyHasCdv.add(existing.ContractId);
        }

        // Paso 1: crear los CDV placeholder.
        List<ContractDocumentVersion> cdvs = new List<ContractDocumentVersion>();
        Map<Integer, Id> idxToContract = new Map<Integer, Id>();
        for (Id cid : contractIds) {
            if (alreadyHasCdv.contains(cid)) {
                continue;
            }
            Contract c = contractById.get(cid);
            String accountName = (c != null && c.Account != null && c.Account.Name != null)
                ? c.Account.Name : 'Account';
            String safeAccount = accountName.replaceAll('[^A-Za-z0-9_]', '_');
            String safeTemplate = templateName.replaceAll('[^A-Za-z0-9_]', '_');

            idxToContract.put(cdvs.size(), cid);
            cdvs.add(new ContractDocumentVersion(
                Name                 = safeAccount + '_' + safeTemplate,
                ContractId           = cid,
                DocumentTemplateId   = documentTemplateId,
                // Active de entrada: la pestaña Documents del Contract sólo
                // muestra "View Contract Document" en lugar del wizard cuando
                // existe una versión Active. El motor DocGen seguirá enlazando
                // los archivos al CDV via SourceObjectId aunque ya esté Active.
                Status               = 'Active',
                CreationProcessType  = 'Generate',
                VersionNumber        = 1
            ));
        }
        if (cdvs.isEmpty()) {
            return;
        }
        Database.SaveResult[] cdvResults = Database.insert(cdvs, false);

        // Paso 2: por cada CDV insertada con éxito, lanzar DocumentGenerationProcess
        List<DocumentGenerationProcess> dgps = new List<DocumentGenerationProcess>();
        for (Integer i = 0; i < cdvResults.size(); i++) {
            Database.SaveResult sr = cdvResults[i];
            Id cid = idxToContract.get(i);
            if (!sr.isSuccess()) {
                String errs = '';
                for (Database.Error e : sr.getErrors()) {
                    errs += e.getStatusCode() + ': ' + e.getMessage() + '; ';
                }
                System.debug(LoggingLevel.ERROR,
                    'GenerateContractDocumentQueueable: CDV insert failed for Contract=' +
                    cid + ' errors=' + errs);
                continue;
            }
            Id cdvId = sr.getId();
            Contract c = contractById.get(cid);
            String title = buildDocumentTitle(c, templateName);

            DocumentGenerationProcess dgp = new DocumentGenerationProcess();
            dgp.Type = 'GenerateAndConvert';
            dgp.DocumentInputType = 'DocumentTemplate';
            dgp.DocumentTemplateId = documentTemplateId;
            dgp.DocGenApiVersionType = 'Advanced';
            dgp.DocGenAdditionalInputType = 'ContextService';
            dgp.DocGenAdditionalInput = (String) cid;
            dgp.SourceObjectId = (String) cdvId;
            dgp.RequestText = JSON.serialize(new Map<String, Object>{
                'EmailNotificationOnDocumentGeneration' => 'False',
                'keepIntermediate' => true,
                'title' => title
            });
            dgps.add(dgp);
        }

        if (dgps.isEmpty()) {
            return;
        }

        Database.SaveResult[] dgpResults = Database.insert(dgps, false);
        for (Integer i = 0; i < dgpResults.size(); i++) {
            Database.SaveResult sr = dgpResults[i];
            if (!sr.isSuccess()) {
                String errs = '';
                for (Database.Error e : sr.getErrors()) {
                    errs += e.getStatusCode() + ': ' + e.getMessage() + '; ';
                }
                System.debug(LoggingLevel.ERROR,
                    'GenerateContractDocumentQueueable: DGP insert failed: ' + errs);
            }
        }
    }

    @TestVisible
    private static String buildDocumentTitle(Contract c, String templateName) {
        String tplSuffix = (templateName == null || templateName.length() == 0)
            ? FALLBACK_TEMPLATE_NAME
            : templateName;
        if (c == null) return 'Contract_' + tplSuffix;
        String accountName = (c.Account != null && c.Account.Name != null) ? c.Account.Name : 'Account';
        String contractNumber = (c.ContractNumber != null) ? c.ContractNumber : '';
        String safe = accountName.replaceAll('[^A-Za-z0-9_]', '_');
        return contractNumber != null && contractNumber.length() > 0
            ? safe + '_' + contractNumber
            : safe + '_' + tplSuffix;
    }
}
