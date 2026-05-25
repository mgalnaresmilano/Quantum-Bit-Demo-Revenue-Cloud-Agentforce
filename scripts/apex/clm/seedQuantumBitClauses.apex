// ═════════════════════════════════════════════════════════════════════════════
// Crea las 12 DocumentClauseSet + DocumentClause "QuantumBit *" análogas a las
// "Feedzai *" ya existentes, sustituyendo en el contenido y descripción
// cualquier mención a "Feedzai" por "QuantumBit" (preservando capitalización).
//
// Estructura espejo de Feedzai:
//   • 1 DocumentClauseSet por cláusula (mismo nombre que la cláusula).
//   • DocumentClause apunta al DocumentClauseSet vía DocumentClauseSetId
//     (campo obligatorio).
//
// Estas cláusulas no son requeridas por el motor de doc gen (el .docx de
// QuantumBitMSA ya tiene el texto embebido). Existen para alimentar la
// biblioteca de cláusulas que aparece en el Word add-in y en la sección
// "Document Clauses" de Salesforce Contracts.
//
// Idempotente por Name: si "QuantumBit <suffix>" ya existe (clause o set),
// se respeta y reusa.
// ═════════════════════════════════════════════════════════════════════════════

final String FROM_BRAND_UPPER = 'FEEDZAI';
final String FROM_BRAND_MIXED = 'Feedzai';
final String FROM_BRAND_LOWER = 'feedzai';
final String TO_BRAND_UPPER   = 'QUANTUMBIT';
final String TO_BRAND_MIXED   = 'QuantumBit';
final String TO_BRAND_LOWER   = 'quantumbit';
final String NAME_PREFIX_FROM = 'Feedzai';
final String NAME_PREFIX_TO   = 'QuantumBit';

// 1) Recoger todas las cláusulas Feedzai* origen + su set.
List<DocumentClause> source = [
    SELECT Id, Name, Content, Description, Format, Language, Status, Version,
           DocumentClauseSetId,
           DocumentClauseSet.Name, DocumentClauseSet.Category,
           DocumentClauseSet.DefaultLanguage, DocumentClauseSet.Status,
           DocumentClauseSet.CategoryReferenceId
    FROM DocumentClause
    WHERE Name LIKE 'Feedzai %'
    ORDER BY Name
];
if (source.isEmpty()) {
    System.debug(LoggingLevel.WARN,
        '⚠️ No se encontraron DocumentClause con prefijo "Feedzai ". ' +
        'Nada que clonar.');
    return;
}
System.debug('🔎 Encontradas ' + source.size() + ' cláusulas Feedzai*');

// 2) Calcular nombres destino para clause y set.
Set<String> targetClauseNames = new Set<String>();
Set<String> targetSetNames = new Set<String>();
Map<String, String> sourceClauseNameToTarget = new Map<String, String>();
Map<String, String> sourceSetNameToTarget = new Map<String, String>();

for (DocumentClause c : source) {
    String suffix = c.Name.removeStart(NAME_PREFIX_FROM + ' ');
    String tgtClauseName = NAME_PREFIX_TO + ' ' + suffix;
    sourceClauseNameToTarget.put(c.Name, tgtClauseName);
    targetClauseNames.add(tgtClauseName);

    if (c.DocumentClauseSet != null && c.DocumentClauseSet.Name != null) {
        String setSuffix = c.DocumentClauseSet.Name.removeStart(NAME_PREFIX_FROM + ' ');
        String tgtSetName = NAME_PREFIX_TO + ' ' + setSuffix;
        sourceSetNameToTarget.put(c.DocumentClauseSet.Name, tgtSetName);
        targetSetNames.add(tgtSetName);
    }
}

// 3) Crear DocumentClauseSet QuantumBit* que falten (mirror de cada Feedzai set).
Map<String, Id> existingSetIdByName = new Map<String, Id>();
for (DocumentClauseSet s : [
    SELECT Id, Name FROM DocumentClauseSet WHERE Name IN :targetSetNames
]) {
    existingSetIdByName.put(s.Name, s.Id);
}

List<DocumentClauseSet> setsToInsert = new List<DocumentClauseSet>();
Map<String, DocumentClauseSet> sourceSetByName = new Map<String, DocumentClauseSet>();
for (DocumentClause c : source) {
    if (c.DocumentClauseSet == null) continue;
    if (!sourceSetByName.containsKey(c.DocumentClauseSet.Name)) {
        sourceSetByName.put(c.DocumentClauseSet.Name, c.DocumentClauseSet);
    }
}
for (String srcSetName : sourceSetByName.keySet()) {
    String tgtSetName = sourceSetNameToTarget.get(srcSetName);
    if (existingSetIdByName.containsKey(tgtSetName)) continue;
    DocumentClauseSet src = sourceSetByName.get(srcSetName);
    // Solo Name + Category + DefaultLanguage son writeable en DocumentClauseSet.
    // Status/CategoryReferenceId los asigna la plataforma automáticamente al
    // crearse (ambos defaultean a "Active" / al match de Category).
    setsToInsert.add(new DocumentClauseSet(
        Name            = tgtSetName,
        Category        = src.Category,
        DefaultLanguage = src.DefaultLanguage != null ? src.DefaultLanguage : 'en_US'
    ));
}
if (!setsToInsert.isEmpty()) {
    insert setsToInsert;
    for (DocumentClauseSet s : setsToInsert) {
        existingSetIdByName.put(s.Name, s.Id);
    }
    System.debug('✅ ' + setsToInsert.size() + ' DocumentClauseSet creados');
} else {
    System.debug('♻️ Todos los DocumentClauseSet QuantumBit* ya existían');
}

// 4) Crear DocumentClause QuantumBit* que falten, apuntando al set destino.
Set<String> existingClauseNames = new Set<String>();
for (DocumentClause c : [
    SELECT Name FROM DocumentClause WHERE Name IN :targetClauseNames
]) {
    existingClauseNames.add(c.Name);
}
System.debug('♻️ Ya existían ' + existingClauseNames.size() + ' cláusulas QuantumBit*');

List<DocumentClause> toInsert = new List<DocumentClause>();
for (DocumentClause c : source) {
    String tgtClauseName = sourceClauseNameToTarget.get(c.Name);
    if (existingClauseNames.contains(tgtClauseName)) {
        continue;
    }
    String tgtSetName = (c.DocumentClauseSet != null)
        ? sourceSetNameToTarget.get(c.DocumentClauseSet.Name) : null;
    Id tgtSetId = tgtSetName != null ? existingSetIdByName.get(tgtSetName) : null;
    if (tgtSetId == null) {
        System.debug(LoggingLevel.WARN,
            '⚠️ Falta DocumentClauseSet destino para ' + tgtClauseName + ' — skip.');
        continue;
    }
    String newContent = c.Content != null
        ? c.Content
            .replace(FROM_BRAND_UPPER, TO_BRAND_UPPER)
            .replace(FROM_BRAND_MIXED, TO_BRAND_MIXED)
            .replace(FROM_BRAND_LOWER, TO_BRAND_LOWER)
        : null;
    String newDescription = c.Description != null
        ? c.Description
            .replace(FROM_BRAND_UPPER, TO_BRAND_UPPER)
            .replace(FROM_BRAND_MIXED, TO_BRAND_MIXED)
            .replace(FROM_BRAND_LOWER, TO_BRAND_LOWER)
        : null;
    // La plataforma exige Status=Draft en el insert. Tras la inserción
    // intentamos un update a 'Active' para alinearlas con las Feedzai*.
    toInsert.add(new DocumentClause(
        Name                = tgtClauseName,
        Content             = newContent,
        Description         = newDescription,
        Format              = c.Format != null ? c.Format : 'Non_Formatted',
        Language            = c.Language != null ? c.Language : 'en_US',
        Status              = 'Draft',
        Version             = c.Version != null ? c.Version : 1,
        DocumentClauseSetId = tgtSetId
    ));
}

if (toInsert.isEmpty()) {
    System.debug('✅ Nada que insertar: todas las cláusulas QuantumBit* ya existen.');
    return;
}

insert toInsert;

// Intentar activar las cláusulas recién insertadas (best-effort).
List<DocumentClause> toActivate = new List<DocumentClause>();
for (DocumentClause c : toInsert) {
    toActivate.add(new DocumentClause(Id = c.Id, Status = 'Active'));
}
try {
    Database.SaveResult[] upd = Database.update(toActivate, false);
    Integer activated = 0;
    for (Database.SaveResult sr : upd) {
        if (sr.isSuccess()) activated++;
    }
    System.debug('✅ ' + activated + '/' + toActivate.size() +
        ' cláusulas activadas (Status=Active).');
} catch (Exception e) {
    System.debug(LoggingLevel.WARN,
        '⚠️ No se pudieron activar todas las cláusulas: ' + e.getMessage());
}

System.debug('═════════════════════════════════════════════════════════════════');
System.debug('🎯 ' + toInsert.size() + ' DocumentClause "QuantumBit *" creadas:');
for (DocumentClause c : toInsert) {
    System.debug('   • ' + c.Name + ' (' + c.Id + ')');
}
System.debug('═════════════════════════════════════════════════════════════════');
