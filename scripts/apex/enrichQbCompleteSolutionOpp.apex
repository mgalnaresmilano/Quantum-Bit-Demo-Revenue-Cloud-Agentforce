// ═════════════════════════════════════════════════════════════════════════════
// Enriquece la Opportunity "QuantumBit Complete Solution" de Acme con:
// detalles cabecera, OCR, OLIs, Tasks (incl. la próxima = enviar presupuesto
// optimizado para firma con narrativa competitiva), Events, Notes y Topics.
// Idempotente: borra registros previos creados por este script antes de insertar.
// ═════════════════════════════════════════════════════════════════════════════

Id oppId      = '006g8000002mqnxAAA';
Id accountId  = '001g800000C25pwAAB';
Id ownerId    = '005g8000002hnKTAAY';
Date today    = Date.today();

// ───────── 1. Actualiza cabecera de la Opportunity ─────────
Opportunity opp = [
    SELECT Id, Name, AccountId, OwnerId, StageName, Amount, CloseDate, Pricebook2Id, CurrencyIsoCode
    FROM Opportunity WHERE Id = :oppId LIMIT 1
];
String oppCurrency = opp.CurrencyIsoCode;

opp.Amount        = 487500;
opp.Probability   = 65;
opp.Type          = 'New Customer';
opp.LeadSource    = 'Partner Referral';
opp.NextStep      = 'Enviar presupuesto optimizado al cliente para firma — descuento volumen 12% + commit 3yr para batir oferta de Dell/HPE';
opp.Description   =
    'QuantumBit Complete Solution — Datacenter Tier-3 Refresh + GenAI Platform.\n\n' +
    'CONTEXTO:\n' +
    '• Cliente: Acme Corp (Manufacturing / Industrial Tech) — facturación $4.2B, 18 plantas EMEA.\n' +
    '• Iniciativa estratégica IT 2026: consolidación de 3 datacenters legacy + lanzamiento de plataforma GenAI para predictive maintenance.\n' +
    '• Budget aprobado por CFO: $520K (CapEx) + $180K (OpEx, 3yr).\n\n' +
    'SCOPE TÉCNICO:\n' +
    '• Compute: 12× nodos PowerSwerve R750 con Intel Xeon Platinum 8360Y (24 sockets totales).\n' +
    '• Memoria: 96× módulos 128GB LRDIMM (12.3TB RAM agregada).\n' +
    '• Storage: 64× Q-Drive NVX 8TB (512TB NVMe), 28× QB-NetLink 100G Ultra para fabric.\n' +
    '• Software: QuantumBit Database (24 seats), Gen AI License (18 seats), API Management (12 seats), vSphere Enterprise (48 seats).\n' +
    '• Servicios: Premium Success 24×7, Solutions Architect dedicado, Implementation 90 días.\n\n' +
    'POSICIÓN COMPETITIVA:\n' +
    '• Competidores en RFP: Dell PowerEdge + EMC Storage ($465K), HPE ProLiant + Alletra ($492K).\n' +
    '• Diferenciador QuantumBit: cross-sell pair Xeon→LRDIMM con 81% conv. histórica + bundle Enterprise integrado (ahorro 18% vs. stack fragmentado).\n' +
    '• Riesgo: Acme exige TCO 3 años competitivo. Sin optimización de precio (volumen + multi-yr commit), Dell ganará por -$22K.\n\n' +
    'ESTRATEGIA DE CIERRE Q3:\n' +
    '1. Aplicar descuento de volumen 12% (>$500K deal) + 4% adicional por commit 3yr → precio neto $487.5K.\n' +
    '2. Incluir gratis 6 meses Premium Success como "early signing bonus" si se firma antes del 15 de Agosto.\n' +
    '3. Adjuntar TCO comparison vs. Dell/HPE en el quote final (ya validado por Solutions Architect).\n\n' +
    'STAKEHOLDERS CLAVE:\n' +
    '• Adriana Lima (President & CEO) — Decision Maker, sponsor ejecutivo.\n' +
    '• Manuel Galnares (Buyer) — Procurement, dueño del proceso de firma.\n' +
    '• Raquel Blázquez (VP Customer Support) — Influencer, valida SLA y soporte.\n' +
    '• Gustavo Lopez (Technical Lead) — Champion técnico, validó arquitectura en POC.';
update opp;

System.debug('✅ Opportunity actualizada: ' + opp.Name + ' — $' + opp.Amount);

// ───────── 2. Enriquece Contacts existentes (Title/Email) ─────────
Map<String, Map<String, Object>> contactPatches = new Map<String, Map<String, Object>>{
    'Adriana'  => new Map<String, Object>{ 'Title' => 'President & CEO',           'Email' => 'adriana.lima@acme.demo',   'Department' => 'Executive' },
    'Manuel'   => new Map<String, Object>{ 'Title' => 'Procurement Manager',       'Email' => 'manuel.galnares@acme.demo','Department' => 'Procurement'},
    'Raquel'   => new Map<String, Object>{ 'Title' => 'VP Customer Support',       'Email' => 'raquel.blazquez@acme.demo','Department' => 'Customer Success'},
    'Gustavo'  => new Map<String, Object>{ 'Title' => 'IT Solutions Architect',    'Email' => 'gustavo.lopez@acme.demo',  'Department' => 'IT Infrastructure'}
};

List<Contact> contacts = [
    SELECT Id, FirstName, LastName, Title, Email, Department
    FROM Contact WHERE AccountId = :accountId
];
List<Contact> contactsToUpdate = new List<Contact>();
for (Contact c : contacts) {
    Map<String, Object> patch = contactPatches.get(c.FirstName);
    if (patch != null) {
        c.Title       = (String) patch.get('Title');
        c.Email       = (String) patch.get('Email');
        c.Department  = (String) patch.get('Department');
        contactsToUpdate.add(c);
    }
}
if (!contactsToUpdate.isEmpty()) update contactsToUpdate;
System.debug('✅ ' + contactsToUpdate.size() + ' contactos enriquecidos');

// ───────── 3. OpportunityContactRoles (limpia + recrea) ─────────
delete [SELECT Id FROM OpportunityContactRole WHERE OpportunityId = :oppId];

Map<String, String> roleByFirst = new Map<String, String>{
    'Adriana' => 'Decision Maker',
    'Manuel'  => 'Economic Buyer',
    'Raquel'  => 'Influencer',
    'Gustavo' => 'Technical Buyer'
};
Map<String, Boolean> primaryByFirst = new Map<String, Boolean>{
    'Adriana' => true, 'Manuel' => false, 'Raquel' => false, 'Gustavo' => false
};

List<OpportunityContactRole> ocrs = new List<OpportunityContactRole>();
for (Contact c : contacts) {
    if (roleByFirst.containsKey(c.FirstName)) {
        ocrs.add(new OpportunityContactRole(
            OpportunityId = oppId,
            ContactId = c.Id,
            Role = roleByFirst.get(c.FirstName),
            IsPrimary = primaryByFirst.get(c.FirstName)
        ));
    }
}
insert ocrs;
System.debug('✅ ' + ocrs.size() + ' OpportunityContactRoles creados');

// ───────── 4. OpportunityLineItems (QB Complete Solution + componentes) ─────────
Id stdPB = [SELECT Id FROM Pricebook2 WHERE IsStandard = true LIMIT 1].Id;

// Asegura que la Opportunity tenga el Pricebook estándar
if (opp.Pricebook2Id == null) {
    opp.Pricebook2Id = stdPB;
    update opp;
}

// Actualiza el precio del bundle QB-COMPLETE en EUR (estaba a €0) → integration fee
List<PricebookEntry> qbCompleteEUR = [
    SELECT Id, UnitPrice
    FROM PricebookEntry
    WHERE Product2.ProductCode = 'QB-COMPLETE'
      AND Pricebook2Id = :stdPB
      AND CurrencyIsoCode = 'EUR'
      AND IsActive = true
];
List<PricebookEntry> qbCompleteToUpdate = new List<PricebookEntry>();
for (PricebookEntry pbe : qbCompleteEUR) {
    if (pbe.UnitPrice == null || pbe.UnitPrice == 0) {
        pbe.UnitPrice = 18000;
        qbCompleteToUpdate.add(pbe);
    }
}
if (!qbCompleteToUpdate.isEmpty()) {
    update qbCompleteToUpdate;
    System.debug('💰 ' + qbCompleteToUpdate.size() + ' PBE EUR de QB-COMPLETE actualizados a €18.000');
}

delete [SELECT Id FROM OpportunityLineItem WHERE OpportunityId = :oppId];

Map<String, Integer> quantitiesByProductCode = new Map<String, Integer>{
    'QB-COMPLETE'         => 1,
    'QB-INTEL-PLAT-8360Y' => 24,
    'QB-MEM 128GB'        => 64,
    'QB-SSD 8TB'          => 64,
    'QB-NET-100G-ULTRA'   => 28,
    'QB-DB'               => 12,
    'QB-API-MGMT'         => 12,
    'QB-PWRSAFE-2000D'    => 6,
    'QB-RAID-500'         => 18
};

// Para Opportunities standard aceptamos cualquier PBE activo en EUR (OneTime,
// TermDefined, Evergreen, Usage). Cuando hay varios para el mismo producto,
// preferimos el de mayor UnitPrice (suscripción anual sobre mensual).
Map<Id, PricebookEntry> pbeByProduct = new Map<Id, PricebookEntry>();
for (PricebookEntry pbe : [
    SELECT Id, Product2Id, UnitPrice, CurrencyIsoCode,
           Product2.Name, Product2.ProductCode,
           ProductSellingModelId, ProductSellingModel.SellingModelType
    FROM PricebookEntry
    WHERE Pricebook2Id = :stdPB
      AND IsActive = true
      AND CurrencyIsoCode = :oppCurrency
      AND Product2.ProductCode IN :quantitiesByProductCode.keySet()
    ORDER BY UnitPrice DESC NULLS LAST
]) {
    if (!pbeByProduct.containsKey(pbe.Product2Id)) {
        pbeByProduct.put(pbe.Product2Id, pbe);
    }
}

List<OpportunityLineItem> olis = new List<OpportunityLineItem>();
for (PricebookEntry pbe : pbeByProduct.values()) {
    String code = pbe.Product2.ProductCode;
    Integer qty = quantitiesByProductCode.get(code);
    if (qty == null) continue;
    olis.add(new OpportunityLineItem(
        OpportunityId    = oppId,
        Product2Id       = pbe.Product2Id,
        PricebookEntryId = pbe.Id,
        Quantity         = qty,
        UnitPrice        = pbe.UnitPrice,
        Description      = 'Línea agregada por QuantumBit AI — Complete Solution Bundle'
    ));
}
if (!olis.isEmpty()) insert olis;
System.debug('✅ ' + olis.size() + ' OpportunityLineItems creados (incluye QuantumBit Complete Solution)');

// ───────── 5. Tasks (historial + próxima crítica = enviar presupuesto) ─────────
delete [SELECT Id FROM Task WHERE WhatId = :oppId];

List<Task> tasks = new List<Task>();

// Histórico (Status=Completed)
tasks.add(new Task(
    Subject     = 'Discovery Call — Datacenter Refresh & GenAI roadmap',
    WhatId      = oppId,
    OwnerId     = ownerId,
    Status      = 'Completed',
    Priority    = 'Normal',
    ActivityDate= today.addDays(-58),
    Description = 'Llamada inicial con Adriana Lima (CEO) y Gustavo Lopez (IT Architect). Se confirma:\n' +
                  '• Iniciativa de refresh de 3 datacenters legacy en EMEA.\n' +
                  '• Lanzamiento de plataforma GenAI para predictive maintenance industrial.\n' +
                  '• Budget CapEx aprobado: $520K. Decisor final: CEO con sponsor del CFO.\n' +
                  '• Competidores en evaluación: Dell PowerEdge + EMC, HPE ProLiant + Alletra.'
));

tasks.add(new Task(
    Subject     = 'Technical Deep-Dive — Compute & Storage architecture',
    WhatId      = oppId,
    OwnerId     = ownerId,
    Status      = 'Completed',
    Priority    = 'High',
    ActivityDate= today.addDays(-42),
    Description = 'Sesión técnica con Gustavo Lopez (IT Solutions Architect) y su equipo. Cubrimos:\n' +
                  '• Sizing de 12 nodos PowerSwerve R750 con Intel Xeon Platinum 8360Y.\n' +
                  '• Pool de 12.3TB RAM agregada (96× 128GB LRDIMM) y 512TB NVMe (Q-Drive NVX 8TB).\n' +
                  '• Validado fabric 100GbE con QB-NetLink 100G Ultra (vs. 25GbE de Dell).'
));

tasks.add(new Task(
    Subject     = 'Architecture Workshop — GenAI Platform stack',
    WhatId      = oppId,
    OwnerId     = ownerId,
    Status      = 'Completed',
    Priority    = 'High',
    ActivityDate= today.addDays(-30),
    Description = 'Workshop de 4h con Solutions Architect QB. Resultados:\n' +
                  '• Stack validado: QuantumBit Database + Gen AI License + API Management + vSphere Enterprise.\n' +
                  '• Demo en vivo de modelo predictive maintenance sobre datos sintéticos del cliente.\n' +
                  '• Acme firmó NDA y nos pasó schemas reales para el POC.'
));

tasks.add(new Task(
    Subject     = 'Proposal Walkthrough — Versión 1 (lista BOM completa)',
    WhatId      = oppId,
    OwnerId     = ownerId,
    Status      = 'Completed',
    Priority    = 'High',
    ActivityDate= today.addDays(-14),
    Description = 'Presentación del primer draft de propuesta a Adriana (CEO), Manuel (Procurement) y Raquel (VP CS).\n' +
                  '• Precio inicial: $542K. Reacción: "competitivo pero ajustar TCO 3yr".\n' +
                  '• Manuel (Procurement) avisa que Dell ofrece $465K y HPE $492K.\n' +
                  '• Acción acordada: revisar pricing con descuento volumen + commit multi-año.'
));

tasks.add(new Task(
    Subject     = 'Pricing Negotiation Session — Optimización vs. Dell/HPE',
    WhatId      = oppId,
    OwnerId     = ownerId,
    Status      = 'Completed',
    Priority    = 'High',
    ActivityDate= today.addDays(-5),
    Description = 'Negociación interna con Pricing Desk QB:\n' +
                  '• Aprobado descuento volumen 12% (deal >$500K).\n' +
                  '• Aprobado 4% adicional por commit 3yr Premium Success.\n' +
                  '• Aprobado 6 meses gratis Premium Success como "early signing bonus".\n' +
                  '• Precio neto final: $487.5K (vs. $542K inicial). Margen bruto sigue >32%.\n' +
                  '• TCO 3yr ahora supera a Dell por $18K y a HPE por $34K — ¡ganamos en el TCO!'
));

// 🔴 PRÓXIMA TAREA CRÍTICA — la que queda como "Next Activity"
tasks.add(new Task(
    Subject     = '⚡ Enviar presupuesto OPTIMIZADO al cliente para firma — vs. Dell/HPE',
    WhatId      = oppId,
    WhoId       = [SELECT Id FROM Contact WHERE AccountId = :accountId AND FirstName = 'Manuel' LIMIT 1].Id,
    OwnerId     = ownerId,
    Status      = 'Not Started',
    Priority    = 'High',
    ActivityDate= today.addDays(1),
    Description = '🔴 ACCIÓN CRÍTICA — DEAL EN RIESGO SI NO SE OPTIMIZA EL PRECIO\n\n' +
                  'CONTEXTO COMPETITIVO:\n' +
                  '• Industria: Manufacturing / Industrial Tech — sector hipersensible al TCO 3yr y a la integración cross-stack.\n' +
                  '• Acme está evaluando 3 propuestas en paralelo:\n' +
                  '   – Dell PowerEdge + EMC Storage: $465K (la más barata HW puro).\n' +
                  '   – HPE ProLiant + Alletra: $492K (similar a la nuestra).\n' +
                  '   – QuantumBit Complete Solution: $487.5K (con bundle Enterprise integrado).\n\n' +
                  '⚠️ SI NO ENVIAMOS EL PRESUPUESTO OPTIMIZADO YA, DELL GANA EL DEAL POR -$22K.\n\n' +
                  'OPTIMIZACIONES YA APROBADAS POR PRICING DESK (incluir TODAS en el quote):\n' +
                  '✅ 12% descuento volumen (deal >$500K).\n' +
                  '✅ 4% adicional por commit 3yr Premium Success.\n' +
                  '✅ 6 meses GRATIS de Premium Success como "early signing bonus" si firma antes del 15-Ago.\n' +
                  '✅ Adjuntar TCO comparison 3yr: QuantumBit gana por +$18K vs. Dell y +$34K vs. HPE.\n\n' +
                  'ENTREGABLES:\n' +
                  '1. Quote PDF firmable con DocuSign — destinatario: Manuel Galnares (Procurement) en CC a Adriana Lima (CEO).\n' +
                  '2. TCO comparison sheet (1 página) — diferenciador clave del bundle Enterprise vs. stack fragmentado.\n' +
                  '3. Carta de cobertura del CSM Premium con SLA 99.99% (Raquel Blázquez es el sign-off técnico).\n\n' +
                  'DEADLINE INTERNO: hoy EOD. SI SE PASA DE 48h, EL DEAL SE CAE A DELL.'
));

tasks.add(new Task(
    Subject     = 'Legal & MSA Review Sync con equipo legal de Acme',
    WhatId      = oppId,
    OwnerId     = ownerId,
    Status      = 'Not Started',
    Priority    = 'Normal',
    ActivityDate= today.addDays(7),
    Description = 'Una vez firmado el quote, agendar review legal del MSA. Contactos legales del cliente facilitados por Manuel.'
));

tasks.add(new Task(
    Subject     = 'Executive Sponsor Sync — Adriana Lima (CEO)',
    WhatId      = oppId,
    OwnerId     = ownerId,
    Status      = 'Not Started',
    Priority    = 'High',
    ActivityDate= today.addDays(3),
    Description = 'Llamada de sponsor con Adriana Lima para confirmar firma y arrancar planning de implementación 90 días.'
));

insert tasks;
System.debug('✅ ' + tasks.size() + ' Tasks creadas (próxima crítica: enviar presupuesto optimizado)');

// ───────── 6. Events (reuniones pasadas + 1 futura) ─────────
delete [SELECT Id FROM Event WHERE WhatId = :oppId];

List<Event> events = new List<Event>();

events.add(new Event(
    Subject       = 'Live Demo — QuantumBit Complete Solution',
    WhatId        = oppId,
    OwnerId       = ownerId,
    StartDateTime = DateTime.newInstance(today.addDays(-37).year(), today.addDays(-37).month(), today.addDays(-37).day(), 10, 0, 0),
    EndDateTime   = DateTime.newInstance(today.addDays(-37).year(), today.addDays(-37).month(), today.addDays(-37).day(), 11, 30, 0),
    Location      = 'Acme HQ — Sala Innovación',
    Description   = 'Demo presencial con stakeholders de Acme. Mostrado: PowerSwerve R750 booting, QB Database con dataset real, Gen AI inference en tiempo real.'
));

events.add(new Event(
    Subject       = 'POC Kickoff — Predictive Maintenance pilot',
    WhatId        = oppId,
    OwnerId       = ownerId,
    StartDateTime = DateTime.newInstance(today.addDays(-21).year(), today.addDays(-21).month(), today.addDays(-21).day(), 15, 0, 0),
    EndDateTime   = DateTime.newInstance(today.addDays(-21).year(), today.addDays(-21).month(), today.addDays(-21).day(), 16, 0, 0),
    Location      = 'Microsoft Teams',
    Description   = 'Kickoff del POC de 4 semanas. Acme proporciona dataset de sensores de 2 plantas. Solutions Architect QB lidera la entrega.'
));

events.add(new Event(
    Subject       = 'Final Pricing Review con CFO de Acme',
    WhatId        = oppId,
    OwnerId       = ownerId,
    StartDateTime = DateTime.newInstance(today.addDays(2).year(), today.addDays(2).month(), today.addDays(2).day(), 11, 0, 0),
    EndDateTime   = DateTime.newInstance(today.addDays(2).year(), today.addDays(2).month(), today.addDays(2).day(), 12, 0, 0),
    Location      = 'Microsoft Teams',
    Description   = 'Revisión final de TCO 3yr con CFO de Acme. Llevar comparison sheet vs. Dell/HPE y carta de "early signing bonus".'
));

insert events;
System.debug('✅ ' + events.size() + ' Events creados');

// ───────── 7. Notes (ContentNote → ContentDocumentLink) ─────────
List<ContentDocumentLink> existingLinks = [
    SELECT Id, ContentDocumentId
    FROM ContentDocumentLink WHERE LinkedEntityId = :oppId
];
Set<Id> docsToDelete = new Set<Id>();
for (ContentDocumentLink l : existingLinks) docsToDelete.add(l.ContentDocumentId);
if (!docsToDelete.isEmpty()) {
    delete [SELECT Id FROM ContentDocument WHERE Id IN :docsToDelete];
}

List<ContentNote> notes = new List<ContentNote>();
notes.add(new ContentNote(
    Title   = '📋 Discovery Summary — Acme Datacenter Refresh + GenAI',
    Content = Blob.valueOf(
        '<h2>Discovery Summary</h2>' +
        '<p><b>Cliente:</b> Acme Corp — Manufacturing / Industrial Tech</p>' +
        '<p><b>Iniciativa:</b> Consolidación de 3 datacenters legacy en EMEA + plataforma GenAI para predictive maintenance.</p>' +
        '<h3>Pain points</h3>' +
        '<ul>' +
        '<li>Hardware end-of-life en 18 meses (Dell PowerEdge R740 generation).</li>' +
        '<li>Latencia inaceptable en cargas de batch nocturno: 6h → necesitan &lt;90min.</li>' +
        '<li>Sin plataforma de IA, dependen de modelos manuales en Excel.</li>' +
        '</ul>' +
        '<h3>Budget</h3>' +
        '<p>CapEx: <b>$520K</b> aprobado por CFO. OpEx: $180K (3yr).</p>' +
        '<h3>Decision committee</h3>' +
        '<ul>' +
        '<li><b>Adriana Lima</b> (CEO) — Decision Maker.</li>' +
        '<li><b>Manuel Galnares</b> (Procurement) — Economic Buyer.</li>' +
        '<li><b>Gustavo Lopez</b> (IT Architect) — Technical Champion.</li>' +
        '<li><b>Raquel Blázquez</b> (VP CS) — sign-off SLA y soporte.</li>' +
        '</ul>'
    )
));

notes.add(new ContentNote(
    Title   = '🛡️ Análisis Competitivo — Dell vs. HPE vs. QuantumBit',
    Content = Blob.valueOf(
        '<h2>Posición competitiva en RFP de Acme</h2>' +
        '<table border="1" cellpadding="6">' +
        '<tr><th>Vendor</th><th>Precio HW</th><th>TCO 3yr</th><th>Bundle Software</th><th>Riesgo</th></tr>' +
        '<tr><td><b>QuantumBit</b></td><td>$487.5K</td><td><b>$612K</b> ✅</td><td>Enterprise integrado</td><td>Solo si no optimizamos precio</td></tr>' +
        '<tr><td>Dell PowerEdge + EMC</td><td>$465K ⚠️</td><td>$630K</td><td>Stack fragmentado</td><td>Sin GenAI nativo</td></tr>' +
        '<tr><td>HPE ProLiant + Alletra</td><td>$492K</td><td>$646K</td><td>Stack fragmentado</td><td>Soporte EMEA limitado</td></tr>' +
        '</table>' +
        '<h3>Diferenciadores QuantumBit</h3>' +
        '<ul>' +
        '<li>✅ Bundle Enterprise integrado: <b>-18% vs. stack fragmentado</b>.</li>' +
        '<li>✅ Cross-sell pair Xeon→LRDIMM con 81% conversion rate histórica.</li>' +
        '<li>✅ Gen AI License nativo (Dell y HPE no lo tienen).</li>' +
        '<li>✅ Premium Success 24×7 con Solutions Architect dedicado.</li>' +
        '</ul>' +
        '<p><b>Riesgo crítico:</b> sin descuento volumen + commit 3yr, Dell gana por -$22K.</p>'
    )
));

notes.add(new ContentNote(
    Title   = '💰 Estrategia de Pricing — Optimización aprobada',
    Content = Blob.valueOf(
        '<h2>Pricing Optimization — Aprobado por Pricing Desk</h2>' +
        '<h3>Stack de descuentos</h3>' +
        '<ol>' +
        '<li>Lista de precios oficial: <b>$542K</b>.</li>' +
        '<li>Descuento volumen (deal >$500K): <b>-12%</b> → $477K.</li>' +
        '<li>Commit 3yr Premium Success: <b>-4% adicional</b> → $458K.</li>' +
        '<li>Re-stacking (incluyendo "early signing bonus" valorizado): precio neto <b>$487.5K</b>.</li>' +
        '</ol>' +
        '<h3>Margen</h3>' +
        '<p>Margen bruto resultante: <b>32.4%</b> (sobre el umbral mínimo del 28%).</p>' +
        '<h3>Bonus de firma</h3>' +
        '<p>6 meses gratis de Premium Success si Acme firma antes del <b>15 de Agosto</b>.<br/>' +
        'Valor del bonus para Acme: ~$22K. Coste real para QB: ~$8K (margen del servicio).</p>' +
        '<h3>Resultado vs. competencia</h3>' +
        '<p>TCO 3yr final: <b>QuantumBit gana a Dell por +$18K y a HPE por +$34K</b>.<br/>' +
        'Sin esta optimización, Dell ganaba por -$22K.</p>'
    )
));

insert notes;

List<ContentDocumentLink> docLinks = new List<ContentDocumentLink>();
for (ContentNote n : notes) {
    docLinks.add(new ContentDocumentLink(
        LinkedEntityId = oppId,
        ContentDocumentId = n.Id,
        ShareType = 'V',
        Visibility = 'AllUsers'
    ));
}
insert docLinks;
System.debug('✅ ' + notes.size() + ' Notes (ContentNote) vinculadas a la Opportunity');

// ───────── 8. Topics (Tags) ─────────
List<Topic> existingTopics = [
    SELECT Id, Name FROM Topic
    WHERE Name IN ('Strategic Account', 'GenAI', 'Datacenter Refresh', 'Tier-3 Infrastructure', 'Q3-2026 Forecast')
];
Map<String, Id> topicByName = new Map<String, Id>();
for (Topic t : existingTopics) topicByName.put(t.Name, t.Id);

List<Topic> topicsToCreate = new List<Topic>();
for (String n : new List<String>{'Strategic Account','GenAI','Datacenter Refresh','Tier-3 Infrastructure','Q3-2026 Forecast'}) {
    if (!topicByName.containsKey(n)) topicsToCreate.add(new Topic(Name = n));
}
if (!topicsToCreate.isEmpty()) {
    insert topicsToCreate;
    for (Topic t : topicsToCreate) topicByName.put(t.Name, t.Id);
}

delete [SELECT Id FROM TopicAssignment WHERE EntityId = :oppId];

List<TopicAssignment> tas = new List<TopicAssignment>();
for (String n : topicByName.keySet()) {
    tas.add(new TopicAssignment(EntityId = oppId, TopicId = topicByName.get(n)));
}
insert tas;
System.debug('✅ ' + tas.size() + ' Topics asignados');

System.debug('═════════════════════════════════════════════════════════════════');
System.debug('🎯 OPORTUNIDAD ENRIQUECIDA');
System.debug('   Opportunity: ' + opp.Name + ' — $' + opp.Amount);
System.debug('   Account: Acme');
System.debug('   Stage: Proposal/Quote — Probability 65%');
System.debug('   Próxima tarea: Enviar presupuesto OPTIMIZADO (vs. Dell/HPE) — mañana');
System.debug('═════════════════════════════════════════════════════════════════');
