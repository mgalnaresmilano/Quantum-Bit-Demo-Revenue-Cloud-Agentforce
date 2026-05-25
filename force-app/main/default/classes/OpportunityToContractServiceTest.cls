/**
 * Tests para el flujo Opportunity → Closed Won → Contract + doc gen.
 *
 * Lo que verificamos:
 *   - Al pasar la Opp a Closed Won se crea un Contract enlazado vía
 *     SourceOpportunityId, con StartDate=hoy, ContractTerm=12 y EndDate
 *     calculado por la plataforma.
 *   - El record type es "ContractLifecycleManagement".
 *   - Idempotencia: un segundo update no genera un segundo Contract.
 *   - Updates a Opps que no cambian a Closed Won (p.ej. Negotiation→Prospecting
 *     o ya estaban en Closed Won) no crean nuevos contratos.
 *   - Si no existe DocumentTemplate del nombre resuelto, el contrato igual se
 *     crea (fallback graceful documentado en el service).
 *   - Routing por Opp: cuando la Opp.Id está en TEMPLATE_BY_OPP_ID el
 *     resolveTemplateName devuelve el override; el resto cae en
 *     DEFAULT_TEMPLATE_NAME (FeedzaiMSA).
 *
 * No validamos el .docx generado: la generación real la hace el motor de
 * CLM en Queueable (server-side); aquí sólo nos aseguramos de que el job
 * se encole sin error y de que la inserción del ContractDocumentVersion
 * no rompa el flujo cuando hay template.
 */
@isTest
private class OpportunityToContractServiceTest {

    private static final String CLM_RT = 'ContractLifecycleManagement';

    @testSetup
    static void setup() {
        Account a = new Account(Name = 'Test Acme - CLM Trigger');
        insert a;

        // Tres opps en distintos estados; ninguna empieza en Closed Won.
        List<Opportunity> opps = new List<Opportunity>{
            new Opportunity(
                Name = 'Opp A — will go Closed Won',
                AccountId = a.Id,
                StageName = 'Prospecting',
                CloseDate = Date.today().addDays(7)
            ),
            new Opportunity(
                Name = 'Opp B — stays open',
                AccountId = a.Id,
                StageName = 'Prospecting',
                CloseDate = Date.today().addDays(7)
            ),
            new Opportunity(
                Name = 'Opp C — will go Closed Lost',
                AccountId = a.Id,
                StageName = 'Prospecting',
                CloseDate = Date.today().addDays(7)
            )
        };
        insert opps;
    }

    @isTest
    static void closedWon_creates_contract_with_correct_fields() {
        Account a = [SELECT Id FROM Account WHERE Name = 'Test Acme - CLM Trigger' LIMIT 1];
        Opportunity opp = [
            SELECT Id, StageName FROM Opportunity
            WHERE Name = 'Opp A — will go Closed Won' LIMIT 1
        ];

        Test.startTest();
        opp.StageName = 'Closed Won';
        update opp;
        Test.stopTest();

        List<Contract> created = [
            SELECT Id, AccountId, SourceOpportunityId, RecordType.DeveloperName,
                   Status, StartDate, ContractTerm, EndDate
            FROM Contract
            WHERE SourceOpportunityId = :opp.Id
        ];
        System.assertEquals(1, created.size(),
            'Debe crearse exactamente un Contract por Opp Closed Won.');

        Contract c = created[0];
        System.assertEquals(a.Id, c.AccountId, 'AccountId debe propagarse desde la Opp.');
        System.assertEquals(opp.Id, c.SourceOpportunityId,
            'SourceOpportunityId enlaza el Contract con la Opp (related list).');
        System.assertEquals(CLM_RT, c.RecordType.DeveloperName,
            'RecordType debe ser ContractLifecycleManagement.');
        System.assertEquals(Date.today(), c.StartDate, 'StartDate=hoy.');
        System.assertEquals(12, c.ContractTerm, 'ContractTerm=12 meses.');
        // EndDate la calcula la plataforma como StartDate + ContractTerm
        // meses - 1 día (periodo exclusivo, comportamiento estándar de
        // Salesforce Contracts).
        System.assertNotEquals(null, c.EndDate,
            'EndDate debe quedar calculado por la plataforma.');
        System.assertEquals(Date.today().addMonths(12).addDays(-1), c.EndDate,
            'EndDate = StartDate + 12 meses - 1 día (cálculo estándar de Contract).');
    }

    @isTest
    static void same_update_does_not_double_create() {
        Opportunity opp = [
            SELECT Id, StageName FROM Opportunity
            WHERE Name = 'Opp A — will go Closed Won' LIMIT 1
        ];
        opp.StageName = 'Closed Won';
        update opp;

        Integer first = [SELECT count() FROM Contract WHERE SourceOpportunityId = :opp.Id];
        System.assertEquals(1, first);

        Test.startTest();
        // Update arbitrario sin volver a cambiar el stage.
        opp.Description = 'noise update';
        update opp;
        Test.stopTest();

        Integer second = [SELECT count() FROM Contract WHERE SourceOpportunityId = :opp.Id];
        System.assertEquals(1, second,
            'Un update posterior no debe crear un segundo contrato (idempotencia).');
    }

    @isTest
    static void closed_lost_does_not_create_contract() {
        Opportunity opp = [
            SELECT Id, StageName FROM Opportunity
            WHERE Name = 'Opp C — will go Closed Lost' LIMIT 1
        ];

        Test.startTest();
        opp.StageName = 'Closed Lost';
        update opp;
        Test.stopTest();

        Integer count = [SELECT count() FROM Contract WHERE SourceOpportunityId = :opp.Id];
        System.assertEquals(0, count,
            'Closed Lost no debe disparar la creación de Contract.');
    }

    @isTest
    static void update_unrelated_field_does_not_create_contract() {
        Opportunity opp = [
            SELECT Id, StageName FROM Opportunity
            WHERE Name = 'Opp B — stays open' LIMIT 1
        ];

        Test.startTest();
        opp.Description = 'just a comment';
        update opp;
        Test.stopTest();

        Integer count = [SELECT count() FROM Contract WHERE SourceOpportunityId = :opp.Id];
        System.assertEquals(0, count);
    }

    @isTest
    static void reopen_and_close_again_does_not_create_second_contract() {
        Opportunity opp = [
            SELECT Id, StageName FROM Opportunity
            WHERE Name = 'Opp A — will go Closed Won' LIMIT 1
        ];
        opp.StageName = 'Closed Won';
        update opp;

        Integer first = [SELECT count() FROM Contract WHERE SourceOpportunityId = :opp.Id];
        System.assertEquals(1, first);

        // Reabro y vuelvo a cerrar — la segunda vez el handler debe ver que
        // ya existe un Contract para la Opp y NO crear otro.
        opp.StageName = 'Prospecting';
        update opp;

        Test.startTest();
        opp.StageName = 'Closed Won';
        update opp;
        Test.stopTest();

        Integer second = [SELECT count() FROM Contract WHERE SourceOpportunityId = :opp.Id];
        System.assertEquals(1, second,
            'Reabrir y volver a cerrar la Opp no debe crear un segundo contrato.');
    }

    @isTest
    static void empty_input_is_a_noop() {
        Test.startTest();
        OpportunityToContractService.handleClosedWon(null);
        OpportunityToContractService.handleClosedWon(new List<Opportunity>());
        Test.stopTest();

        Integer total = [SELECT count() FROM Contract];
        // No nos importa el valor exacto: lo que medimos es que no haya
        // excepción y que el handler salga limpio en early-return.
        System.assert(total >= 0);
    }

    @isTest
    static void bulk_safe_for_many_opps() {
        Account a = [SELECT Id FROM Account WHERE Name = 'Test Acme - CLM Trigger' LIMIT 1];
        List<Opportunity> bulkOpps = new List<Opportunity>();
        for (Integer i = 0; i < 50; i++) {
            bulkOpps.add(new Opportunity(
                Name = 'Bulk Opp ' + i,
                AccountId = a.Id,
                StageName = 'Prospecting',
                CloseDate = Date.today().addDays(7)
            ));
        }
        insert bulkOpps;

        for (Opportunity o : bulkOpps) {
            o.StageName = 'Closed Won';
        }

        Test.startTest();
        update bulkOpps;
        Test.stopTest();

        Set<Id> oppIds = new Set<Id>();
        for (Opportunity o : bulkOpps) oppIds.add(o.Id);

        Integer total = [SELECT count() FROM Contract WHERE SourceOpportunityId IN :oppIds];
        System.assertEquals(50, total,
            '50 opps Closed Won deben generar 50 contratos en una sola transacción.');
    }

    // ---------------------------------------------------------------------
    // Routing por Opportunity: TEMPLATE_BY_OPP_ID + resolveTemplateName
    // ---------------------------------------------------------------------

    @isTest
    static void resolveTemplateName_returns_override_when_oppId_in_map() {
        // Inyectamos un override de test sin tocar el mapa de producción.
        Opportunity opp = [
            SELECT Id FROM Opportunity
            WHERE Name = 'Opp A — will go Closed Won' LIMIT 1
        ];
        OpportunityToContractService.TEMPLATE_BY_OPP_ID =
            new Map<Id, String>{ opp.Id => 'QuantumBitMSA' };

        Test.startTest();
        String resolved = OpportunityToContractService.resolveTemplateName(opp.Id);
        Test.stopTest();

        System.assertEquals('QuantumBitMSA', resolved,
            'Una Opp en TEMPLATE_BY_OPP_ID debe enrutar a su template override.');
    }

    @isTest
    static void resolveTemplateName_falls_back_to_default_for_other_opps() {
        Opportunity oppA = [
            SELECT Id FROM Opportunity
            WHERE Name = 'Opp A — will go Closed Won' LIMIT 1
        ];
        Opportunity oppB = [
            SELECT Id FROM Opportunity
            WHERE Name = 'Opp B — stays open' LIMIT 1
        ];

        // Solo Opp A está mapeada; Opp B debe caer en el default.
        OpportunityToContractService.TEMPLATE_BY_OPP_ID =
            new Map<Id, String>{ oppA.Id => 'QuantumBitMSA' };

        Test.startTest();
        String forA = OpportunityToContractService.resolveTemplateName(oppA.Id);
        String forB = OpportunityToContractService.resolveTemplateName(oppB.Id);
        String forNull = OpportunityToContractService.resolveTemplateName(null);
        Test.stopTest();

        System.assertEquals('QuantumBitMSA', forA,
            'Opp A está en el mapa: debe devolver QuantumBitMSA.');
        System.assertEquals('FeedzaiMSA', forB,
            'Opp B no está en el mapa: debe caer en DEFAULT_TEMPLATE_NAME.');
        System.assertEquals('FeedzaiMSA', forNull,
            'oppId == null también cae en el default sin lanzar NPE.');
    }
}
