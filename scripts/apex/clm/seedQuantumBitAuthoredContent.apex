// ═════════════════════════════════════════════════════════════════════════════
// Enlaza el DocumentTemplate "QuantumBitMSA" con sus 12 cláusulas QuantumBit*
// vía DocumentAuthoredContent, igual que FeedzaiMSA con sus cláusulas Feedzai.
//
// Esta es la pieza que faltaba para que la pestaña "Associated Clauses" del
// Contract muestre el listado de cláusulas cuando se genera el documento.
// El motor de CLM copia los DocumentAuthoredContent del template hacia el
// ContractDocumentVersion en cada generación.
//
// Cada record tiene:
//   ReferenceObjectId          = DocumentTemplate.Id (QuantumBitMSA)
//   ReferenceObjectRecordType  = 'DocumentTemplate'
//   StandardContentObjectId    = DocumentClause.Id (QuantumBit *)
//   StandardContentObjectType  = 'DocumentClause'
//   ContentType                = 'StandardDocumentClause'
//   ContentGenerationSource    = 'StandardContent'
//   DocAuthoredContentIdentifier = <timestamp>-cl<last5(clauseId)>  (mismo
//                                  formato observado en FeedzaiMSA).
//
// Idempotente: si ya existen DocumentAuthoredContent para (template, clause),
// no se insertan duplicados.
// ═════════════════════════════════════════════════════════════════════════════

final String TEMPLATE_NAME = 'QuantumBitMSA';

List<DocumentTemplate> tpls = [
    SELECT Id FROM DocumentTemplate WHERE Name = :TEMPLATE_NAME LIMIT 1
];
if (tpls.isEmpty()) {
    System.debug(LoggingLevel.ERROR,
        '❌ No existe DocumentTemplate "' + TEMPLATE_NAME + '". ' +
        'Ejecuta antes scripts/apex/clm/createQuantumBitMSATemplate.apex.');
    return;
}
Id templateId = tpls[0].Id;
System.debug('🎯 DocumentTemplate ' + TEMPLATE_NAME + ' = ' + templateId);

// 1) Localizar las 12 cláusulas QuantumBit*.
List<DocumentClause> clauses = [
    SELECT Id, Name FROM DocumentClause
    WHERE Name LIKE 'QuantumBit %' AND Status = 'Active'
    ORDER BY Name
];
if (clauses.isEmpty()) {
    System.debug(LoggingLevel.ERROR,
        '❌ No hay cláusulas QuantumBit* activas. ' +
        'Ejecuta antes scripts/apex/clm/seedQuantumBitClauses.apex.');
    return;
}
System.debug('🔎 ' + clauses.size() + ' cláusulas QuantumBit* localizadas');

// 2) Saltarse los enlaces ya existentes (idempotencia por par template+clause).
Set<Id> clauseIds = new Set<Id>();
for (DocumentClause c : clauses) clauseIds.add(c.Id);
Set<Id> alreadyLinkedClauseIds = new Set<Id>();
for (DocumentAuthoredContent existing : [
    SELECT StandardContentObjectId
    FROM DocumentAuthoredContent
    WHERE ReferenceObjectId = :templateId
      AND StandardContentObjectId IN :clauseIds
      AND ContentType = 'StandardDocumentClause'
]) {
    alreadyLinkedClauseIds.add(existing.StandardContentObjectId);
}
System.debug('♻️ Ya enlazadas: ' + alreadyLinkedClauseIds.size());

// 3) Construir los inserts faltantes.
Long nowMs = System.currentTimeMillis();
List<DocumentAuthoredContent> toInsert = new List<DocumentAuthoredContent>();
for (DocumentClause c : clauses) {
    if (alreadyLinkedClauseIds.contains(c.Id)) continue;
    String shortId = String.valueOf(c.Id);
    if (shortId.length() > 5) {
        shortId = shortId.substring(shortId.length() - 5);
    }
    String identifier = String.valueOf(nowMs) + '-cl' + shortId;
    toInsert.add(new DocumentAuthoredContent(
        ReferenceObjectId            = templateId,
        ReferenceObjectRecordType    = 'DocumentTemplate',
        StandardContentObjectId      = c.Id,
        StandardContentObjectType    = 'DocumentClause',
        ContentType                  = 'StandardDocumentClause',
        ContentGenerationSource      = 'StandardContent',
        DocAuthoredContentIdentifier = identifier,
        IsReviewed                   = false,
        IsLibraryAdditionRequested   = false
    ));
}

if (toInsert.isEmpty()) {
    System.debug('✅ Todas las cláusulas QuantumBit* ya están enlazadas al template.');
    return;
}

insert toInsert;
System.debug('═════════════════════════════════════════════════════════════════');
System.debug('🎯 ' + toInsert.size() + ' DocumentAuthoredContent creados:');
Map<Id, String> nameById = new Map<Id, String>();
for (DocumentClause c : clauses) nameById.put(c.Id, c.Name);
for (DocumentAuthoredContent d : toInsert) {
    System.debug('   • ' + nameById.get(d.StandardContentObjectId) +
        ' → ' + d.Id);
}
System.debug('═════════════════════════════════════════════════════════════════');
