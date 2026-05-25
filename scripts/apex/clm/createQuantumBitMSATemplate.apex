// ═════════════════════════════════════════════════════════════════════════════
// Crea (o reusa) el DocumentTemplate "QuantumBitMSA" análogo al FeedzaiMSA.
//
// Pre-requisito: tener subido el .docx con Title='QuantumBitMSA' en la org.
// Esto lo hace `scripts/clm/clone_feedzai_msa_to_quantumbit.py`, que ya deja
// el ContentDocument creado y muestra su Id por stdout.
//
// El template comparte exactamente la configuración técnica del FeedzaiMSA:
//   Type                       = Microsoft365Word
//   UsageType                  = Contract_Lifecycle_Management
//   DocumentGenerationMechanism= ServerSide
//   TokenMappingType           = JSON
//   TokenMappingMethodType     = ContextService
//   ContextDefinitionName      = ContractsContextDefinition__stdctx
//   ContextMappingName         = QuoteToCntrPersistenceMapping
//
// Idempotente: si ya existe un DocumentTemplate Name='QuantumBitMSA' activo,
// se reusa y solo se garantiza el link DocumentTemplateContentDoc.
// ═════════════════════════════════════════════════════════════════════════════

final String TEMPLATE_NAME = 'QuantumBitMSA';
final String DOC_TITLE     = 'QuantumBitMSA';

// 1) Localizar el ContentDocument subido por el script Python.
List<ContentDocument> docs = [
    SELECT Id, Title
    FROM ContentDocument
    WHERE Title = :DOC_TITLE
    ORDER BY CreatedDate DESC
    LIMIT 1
];
if (docs.isEmpty()) {
    System.debug(LoggingLevel.ERROR,
        '❌ No existe ContentDocument con Title=' + DOC_TITLE + '. ' +
        'Ejecuta primero scripts/clm/clone_feedzai_msa_to_quantumbit.py');
    return;
}
Id contentDocumentId = docs[0].Id;
System.debug('📄 ContentDocument QuantumBitMSA = ' + contentDocumentId);

// 2) Crear o reusar el DocumentTemplate.
List<DocumentTemplate> existing = [
    SELECT Id, Name, IsActive
    FROM DocumentTemplate
    WHERE Name = :TEMPLATE_NAME
    ORDER BY CreatedDate DESC
    LIMIT 1
];

DocumentTemplate tpl;
if (!existing.isEmpty()) {
    tpl = existing[0];
    System.debug('♻️ Reusando DocumentTemplate existente: ' + tpl.Id);
} else {
    tpl = new DocumentTemplate(
        Name                        = TEMPLATE_NAME,
        Status                      = 'Active',
        IsActive                    = true,
        Type                        = 'Microsoft365Word',
        UsageType                   = 'Contract_Lifecycle_Management',
        DocumentGenerationMechanism = 'ServerSide',
        TokenMappingType            = 'JSON',
        TokenMappingMethodType      = 'ContextService',
        ContextDefinitionName       = 'ContractsContextDefinition__stdctx',
        ContextMappingName          = 'QuoteToCntrPersistenceMapping'
    );
    insert tpl;
    System.debug('✅ DocumentTemplate creado: ' + tpl.Id);
}

// 3) Asegurar el link DocumentTemplateContentDoc → ContentDocument.
List<DocumentTemplateContentDoc> links = [
    SELECT Id, ContentDocumentId
    FROM DocumentTemplateContentDoc
    WHERE DocumentTemplateId = :tpl.Id
];
Boolean linkOk = false;
for (DocumentTemplateContentDoc l : links) {
    if (l.ContentDocumentId == contentDocumentId) {
        linkOk = true;
        break;
    }
}
if (!linkOk) {
    DocumentTemplateContentDoc link = new DocumentTemplateContentDoc(
        Name               = TEMPLATE_NAME + '_doc',
        DocumentTemplateId = tpl.Id,
        ContentDocumentId  = contentDocumentId
    );
    insert link;
    System.debug('✅ DocumentTemplateContentDoc creado: ' + link.Id);
} else {
    System.debug('♻️ Link DocumentTemplateContentDoc ya existe.');
}

System.debug('═════════════════════════════════════════════════════════════════');
System.debug('🎯 DocumentTemplate "' + TEMPLATE_NAME + '" listo (Id=' + tpl.Id + ')');
System.debug('   ContentDocument = ' + contentDocumentId);
System.debug('═════════════════════════════════════════════════════════════════');
