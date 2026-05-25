// ═════════════════════════════════════════════════════════════════════════════
// Verificación end-to-end del routing por Opportunity:
//   Opp "QuantumBit Complete Solution" (Id 006g8000002mqnxAAA) en Negotiation
//   ─→ paso a Closed Won
//   ─→ el trigger OpportunityCloseWonToContractTrigger ejecuta el service
//      y crea un Contract con StartDate=hoy, ContractTerm=12.
//   ─→ el service detecta el Opp.Id en TEMPLATE_BY_OPP_ID y encola
//      GenerateContractDocumentQueueable con template "QuantumBitMSA".
//   ─→ se crea un ContractDocumentVersion enlazado al template QuantumBitMSA
//      + un DocumentGenerationProcess que produce el .docx server-side.
//
// El script es idempotente:
//   • Borra previamente cualquier Contract con SourceOpportunityId=Opp.Id
//     (junto con sus ContractDocumentVersion).
//   • Resetea la Opp a Negotiation antes del segundo update a Closed Won
//     para forzar el trigger.
//
// Tras ejecutar este script, esperar 5-10 segundos y consultar:
//   SELECT Status FROM DocumentGenerationProcess
//   WHERE SourceObjectId IN (SELECT Id FROM ContractDocumentVersion
//                            WHERE ContractId = '<nuevo contract>')
// El Status pasará a "Success" cuando el motor termine la generación.
// ═════════════════════════════════════════════════════════════════════════════

Id oppId = '006g8000002mqnxAAA';

Opportunity opp = [
    SELECT Id, Name, StageName, AccountId, IsClosed, IsWon
    FROM Opportunity
    WHERE Id = :oppId
    LIMIT 1
];
System.debug('🎯 Opportunity: ' + opp.Name + ' (stage actual=' + opp.StageName + ')');

// 1) Limpia Contract previo + sus CDV (idempotencia demo).
List<Contract> prev = [
    SELECT Id FROM Contract WHERE SourceOpportunityId = :oppId
];
if (!prev.isEmpty()) {
    Set<Id> prevIds = new Set<Id>();
    for (Contract c : prev) prevIds.add(c.Id);

    delete [SELECT Id FROM ContractDocumentVersion WHERE ContractId IN :prevIds];
    delete prev;
    System.debug('🧹 Borrados ' + prev.size() +
        ' contratos previos + sus ContractDocumentVersion.');
}

// 2) Asegura que la Opp arranca en Negotiation (para que el trigger detecte
//    el cambio Negotiation → Closed Won en la siguiente DML).
if (opp.StageName != 'Negotiation') {
    opp.StageName = 'Negotiation';
    update opp;
    System.debug('↩️ Stage reseteado a Negotiation');
}

// 3) Cierra la Opp como Closed Won.
opp.StageName = 'Closed Won';
update opp;
System.debug('🚀 Stage = Closed Won → trigger ejecutado');

// 4) Verifica el Contract creado.
List<Contract> created = [
    SELECT Id, ContractNumber, AccountId, SourceOpportunityId,
           RecordType.DeveloperName, Status, StartDate, EndDate, ContractTerm
    FROM Contract
    WHERE SourceOpportunityId = :oppId
];
System.assertEquals(1, created.size(),
    'Debe crearse exactamente 1 Contract para la Opp QuantumBit.');
Contract c = created[0];
System.debug('📜 Contract creado: ' + c.Id +
    ' (' + c.ContractNumber + ')' +
    ' Status=' + c.Status +
    ' StartDate=' + c.StartDate +
    ' EndDate=' + c.EndDate +
    ' Term=' + c.ContractTerm + ' meses');

System.assertEquals(Date.today(), c.StartDate, 'StartDate debe ser hoy.');
System.assertEquals(12, c.ContractTerm, 'ContractTerm debe ser 12 meses.');
System.assertEquals(Date.today().addMonths(12).addDays(-1), c.EndDate,
    'EndDate debe ser StartDate + 12 meses - 1 día.');
System.assertEquals('ContractLifecycleManagement', c.RecordType.DeveloperName,
    'RecordType debe ser ContractLifecycleManagement.');

System.debug('✅ Campos del Contract verificados (StartDate=hoy, Term=12, EndDate=+1año).');
System.debug('   El Queueable de doc gen está encolado y se ejecutará en segundo plano.');
System.debug('   En 5-10s consultar ContractDocumentVersion + DocumentGenerationProcess.');
System.debug('═════════════════════════════════════════════════════════════════');
System.debug('🎯 Contract = ' + c.Id);
System.debug('   Inspecciona via SOQL:');
System.debug('   SELECT Id, Name, DocumentTemplate.Name, Status FROM ContractDocumentVersion WHERE ContractId = \'' + c.Id + '\'');
System.debug('═════════════════════════════════════════════════════════════════');
