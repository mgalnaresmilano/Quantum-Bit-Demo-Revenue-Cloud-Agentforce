/**
 * Seed realistic Activities (Tasks + Events) for the Opportunity
 *   "QuantumBit Complete Solution" (Acme) so it looks like a heavily
 *   worked deal in Negotiation stage.
 *
 * Idempotent: removes any prior Tasks/Events on this Opportunity before
 *   re-inserting to keep the timeline clean across re-runs.
 *
 * Final pending Task is the competitive quote optimization.
 */

final Id OPPORTUNITY_ID = '006g8000002mqnxAAA';
final Id ACCOUNT_ID     = '001g800000C25pwAAB';
final Id OWNER_ID       = '005g8000002hnKTAAY'; // Manuel Galnares Milano

// Acme contacts
final Id CONTACT_CEO    = '003g800000ACdxYAAT'; // Adriana Lima  – President & CEO
final Id CONTACT_VPCS   = '003g800000ACdxaAAD'; // Raquel Blázquez – VP Customer Support
final Id CONTACT_BUYER  = '003g800000ACdxZAAT'; // Manuel Galnares – Procurement
final Id CONTACT_TECH   = '003g800000B9iagAAB'; // Gustavo Lopez – Tech sponsor

// --- Clean previous demo data so re-runs are idempotent ----------------
List<Task>  oldTasks  = [SELECT Id FROM Task  WHERE WhatId = :OPPORTUNITY_ID];
List<Event> oldEvents = [SELECT Id FROM Event WHERE WhatId = :OPPORTUNITY_ID];
if (!oldTasks.isEmpty())  delete oldTasks;
if (!oldEvents.isEmpty()) delete oldEvents;

List<Task>  tasks  = new List<Task>();
List<Event> events = new List<Event>();

// =======================================================================
// PHASE 1 — PROSPECTING & QUALIFICATION (early February 2026)
// =======================================================================
events.add(new Event(
    Subject        = 'Llamada inicial de descubrimiento – Acme',
    Description    = 'Primera toma de contacto con Adriana Lima (CEO). Presentación de QuantumBit Suite y validación de fit con su roadmap 2026 de modernización de plataforma.',
    StartDateTime  = DateTime.newInstance(2026, 2, 9, 10, 0, 0),
    EndDateTime    = DateTime.newInstance(2026, 2, 9, 10, 45, 0),
    Location       = 'Zoom',
    WhatId         = OPPORTUNITY_ID,
    WhoId          = CONTACT_CEO,
    OwnerId        = OWNER_ID
));

tasks.add(new Task(
    Subject     = 'Enviar deck corporativo y resumen ejecutivo',
    Description = 'Email post-llamada con el deck institucional, one-pager de QuantumBit Complete Solution y referencias de clientes del sector.',
    Status      = 'Completed',
    Priority    = 'Normal',
    ActivityDate= Date.newInstance(2026, 2, 10),
    TaskSubtype = 'Email',
    WhatId      = OPPORTUNITY_ID,
    WhoId       = CONTACT_CEO,
    OwnerId     = OWNER_ID
));

events.add(new Event(
    Subject       = 'Presentación QuantumBit Suite – Comité directivo',
    Description   = 'Sesión 60 min con comité directivo (CEO + COO + VP CS) para enmarcar la propuesta de valor y casos de uso prioritarios.',
    StartDateTime = DateTime.newInstance(2026, 2, 16, 16, 0, 0),
    EndDateTime   = DateTime.newInstance(2026, 2, 16, 17, 0, 0),
    Location      = 'Acme HQ – Madrid',
    WhatId        = OPPORTUNITY_ID,
    WhoId         = CONTACT_CEO,
    OwnerId       = OWNER_ID
));

// =======================================================================
// PHASE 2 — NEEDS ANALYSIS (late Feb / early March)
// =======================================================================
tasks.add(new Task(
    Subject     = 'Recoger requisitos técnicos del equipo IT',
    Description = 'Sesión informal con Gustavo Lopez para recoger requisitos no funcionales (SLA, integración con SAP, single sign-on Okta).',
    Status      = 'Completed',
    Priority    = 'High',
    ActivityDate= Date.newInstance(2026, 2, 20),
    TaskSubtype = 'Call',
    WhatId      = OPPORTUNITY_ID,
    WhoId       = CONTACT_TECH,
    OwnerId     = OWNER_ID
));

events.add(new Event(
    Subject       = 'Workshop de descubrimiento técnico',
    Description   = 'Workshop 2h con Raquel Blázquez (VP CS) y equipo IT. Mapeo de procesos AS-IS / TO-BE y validación de integraciones críticas.',
    StartDateTime = DateTime.newInstance(2026, 2, 25, 9, 30, 0),
    EndDateTime   = DateTime.newInstance(2026, 2, 25, 11, 30, 0),
    Location      = 'Teams',
    WhatId        = OPPORTUNITY_ID,
    WhoId         = CONTACT_VPCS,
    OwnerId       = OWNER_ID
));

tasks.add(new Task(
    Subject     = 'Documentar requerimientos y compartir con preventa',
    Description = 'BRD inicial con scope funcional, NFRs y dependencias. Enviado a equipo de solution engineering para diseño técnico.',
    Status      = 'Completed',
    Priority    = 'Normal',
    ActivityDate= Date.newInstance(2026, 3, 2),
    TaskSubtype = 'Task',
    WhatId      = OPPORTUNITY_ID,
    OwnerId     = OWNER_ID
));

// =======================================================================
// PHASE 3 — VALUE PROPOSITION & DEMO (March)
// =======================================================================
events.add(new Event(
    Subject       = 'Demo personalizada QuantumBit Complete Solution',
    Description   = 'Demo end-to-end con datos de Acme: catálogo unificado, motor de pricing, configurador guiado y panel de KPIs ejecutivos.',
    StartDateTime = DateTime.newInstance(2026, 3, 11, 11, 0, 0),
    EndDateTime   = DateTime.newInstance(2026, 3, 11, 12, 30, 0),
    Location      = 'Acme HQ – Madrid',
    WhatId        = OPPORTUNITY_ID,
    WhoId         = CONTACT_CEO,
    OwnerId       = OWNER_ID
));

tasks.add(new Task(
    Subject     = 'Enviar grabación de la demo + ROI calculator',
    Description = 'Compartir grabación, recap ejecutivo y modelo de ROI estimado (payback < 14 meses según baseline de Acme).',
    Status      = 'Completed',
    Priority    = 'Normal',
    ActivityDate= Date.newInstance(2026, 3, 12),
    TaskSubtype = 'Email',
    WhatId      = OPPORTUNITY_ID,
    WhoId       = CONTACT_CEO,
    OwnerId     = OWNER_ID
));

tasks.add(new Task(
    Subject     = 'Email seguimiento con caso de éxito Globex',
    Description = 'Envío de caso de éxito Globex (cliente similar): +18% conversion, -22% ciclo de venta y -30% errores de configuración.',
    Status      = 'Completed',
    Priority    = 'Normal',
    ActivityDate= Date.newInstance(2026, 3, 16),
    TaskSubtype = 'Email',
    WhatId      = OPPORTUNITY_ID,
    WhoId       = CONTACT_VPCS,
    OwnerId     = OWNER_ID
));

// =======================================================================
// PHASE 4 — ID DECISION MAKERS (mid March)
// =======================================================================
tasks.add(new Task(
    Subject     = 'Identificar comité de decisión y mapa de poder',
    Description = 'Comité confirmado: CEO (champion), CFO (economic buyer), CIO (technical approver), VP CS (user buyer). Procurement involucrado a partir de la fase de propuesta.',
    Status      = 'Completed',
    Priority    = 'High',
    ActivityDate= Date.newInstance(2026, 3, 20),
    TaskSubtype = 'Task',
    WhatId      = OPPORTUNITY_ID,
    OwnerId     = OWNER_ID
));

events.add(new Event(
    Subject       = 'Sponsor alignment con CFO y CIO de Acme',
    Description   = 'Reunión cerrada con CFO + CIO para alineamiento ejecutivo, validar business case y desbloquear presupuesto.',
    StartDateTime = DateTime.newInstance(2026, 3, 26, 15, 0, 0),
    EndDateTime   = DateTime.newInstance(2026, 3, 26, 16, 0, 0),
    Location      = 'Acme HQ – Madrid',
    WhatId        = OPPORTUNITY_ID,
    WhoId         = CONTACT_CEO,
    OwnerId       = OWNER_ID
));

// =======================================================================
// PHASE 5 — PROPOSAL / QUOTE V1 (April)
// =======================================================================
tasks.add(new Task(
    Subject     = 'Preparar borrador de propuesta económica v1',
    Description = 'Propuesta v1: licencias QuantumBit Complete + Professional Services (12 sem) + Support Premium. Pricing list precio.',
    Status      = 'Completed',
    Priority    = 'High',
    ActivityDate= Date.newInstance(2026, 4, 2),
    TaskSubtype = 'Task',
    WhatId      = OPPORTUNITY_ID,
    OwnerId     = OWNER_ID
));

events.add(new Event(
    Subject       = 'Presentación de propuesta v1 al comité',
    Description   = 'Walkthrough de la propuesta económica y plan de implementación. Q&A con CFO sobre estructura de pago plurianual.',
    StartDateTime = DateTime.newInstance(2026, 4, 9, 10, 0, 0),
    EndDateTime   = DateTime.newInstance(2026, 4, 9, 11, 30, 0),
    Location      = 'Teams',
    WhatId        = OPPORTUNITY_ID,
    WhoId         = CONTACT_CEO,
    OwnerId       = OWNER_ID
));

tasks.add(new Task(
    Subject     = 'Recoger feedback y objeciones de la propuesta',
    Description = 'Objeciones principales: (1) precio por usuario alto vs NeuralCorp, (2) coste de servicios profesionales, (3) cláusula SLA 99.9% insuficiente para operaciones de Acme.',
    Status      = 'Completed',
    Priority    = 'High',
    ActivityDate= Date.newInstance(2026, 4, 14),
    TaskSubtype = 'Call',
    WhatId      = OPPORTUNITY_ID,
    WhoId       = CONTACT_BUYER,
    OwnerId     = OWNER_ID
));

events.add(new Event(
    Subject       = 'Negociación de scope – módulo de IA y add-ons',
    Description   = 'Cliente pide desempaquetar el módulo de IA Predictiva y mantener add-on de analytics. Negociamos paquete recompuesto.',
    StartDateTime = DateTime.newInstance(2026, 4, 21, 12, 0, 0),
    EndDateTime   = DateTime.newInstance(2026, 4, 21, 13, 0, 0),
    Location      = 'Zoom',
    WhatId        = OPPORTUNITY_ID,
    WhoId         = CONTACT_VPCS,
    OwnerId       = OWNER_ID
));

// =======================================================================
// PHASE 6 — NEGOTIATION (May)
// =======================================================================
tasks.add(new Task(
    Subject     = 'Análisis competitivo – NeuralCorp y SkyNet Systems',
    Description = 'Battlecard actualizado:\n• NeuralCorp ofrece -12% en licencias pero sin módulo de configurador.\n• SkyNet Systems ofrece bundle agresivo con financiación a 36 meses.\n• Nuestra ventaja: time-to-value, ecosistema y SLA premium.',
    Status      = 'Completed',
    Priority    = 'High',
    ActivityDate= Date.newInstance(2026, 5, 4),
    TaskSubtype = 'Task',
    WhatId      = OPPORTUNITY_ID,
    OwnerId     = OWNER_ID
));

events.add(new Event(
    Subject       = 'Revisión legal de cláusulas SLA y data residency',
    Description   = 'Sesión con legal Acme + QuantumBit. Acordada SLA 99.95%, créditos de servicio escalonados y data residency EU.',
    StartDateTime = DateTime.newInstance(2026, 5, 7, 10, 0, 0),
    EndDateTime   = DateTime.newInstance(2026, 5, 7, 11, 0, 0),
    Location      = 'Teams',
    WhatId        = OPPORTUNITY_ID,
    WhoId         = CONTACT_BUYER,
    OwnerId       = OWNER_ID
));

tasks.add(new Task(
    Subject     = 'Validar disponibilidad de implementación Q3 2026',
    Description = 'Confirmado con delivery: kick-off 14-jul, go-live 30-sep. Reservados perfiles senior (1 arquitecto + 2 leads).',
    Status      = 'Completed',
    Priority    = 'Normal',
    ActivityDate= Date.newInstance(2026, 5, 12),
    TaskSubtype = 'Task',
    WhatId      = OPPORTUNITY_ID,
    OwnerId     = OWNER_ID
));

events.add(new Event(
    Subject       = 'Negociación final de términos de pago con CFO',
    Description   = 'Acordado pago 40/30/30 (firma / go-live / +6m). Compromiso plurianual a 3 años con cláusula de revisión anual de uso.',
    StartDateTime = DateTime.newInstance(2026, 5, 18, 16, 0, 0),
    EndDateTime   = DateTime.newInstance(2026, 5, 18, 17, 0, 0),
    Location      = 'Acme HQ – Madrid',
    WhatId        = OPPORTUNITY_ID,
    WhoId         = CONTACT_CEO,
    OwnerId       = OWNER_ID
));

tasks.add(new Task(
    Subject     = 'Confirmar alcance final de servicios profesionales',
    Description = 'Scope cerrado: 12 semanas, 2 entornos (UAT + Prod), 5 integraciones (SAP, Okta, Marketo, ServiceNow, Power BI). Excluido data migration legacy (asume Acme).',
    Status      = 'Completed',
    Priority    = 'High',
    ActivityDate= Date.newInstance(2026, 5, 20),
    TaskSubtype = 'Task',
    WhatId      = OPPORTUNITY_ID,
    WhoId       = CONTACT_TECH,
    OwnerId     = OWNER_ID
));

// =======================================================================
// PHASE 7 — NEXT STEP (OPEN) — LA TAREA QUE PIDE EL USUARIO
// =======================================================================
tasks.add(new Task(
    Subject     = 'Crear presupuesto competitivo final – optimizar descuentos para no perder vs competencia',
    Description = 'Generar Quote definitivo para Acme antes del cierre.\n\nOBJETIVO: ganar el deal frente a NeuralCorp (-12% licencias) y SkyNet (financiación 36m) protegiendo margen.\n\nDIRECTRICES DE OPTIMIZACIÓN DE DESCUENTOS:\n• Licencias QuantumBit Complete: aplicar descuento volumen escalonado (target -15%) condicionado a compromiso 3 años.\n• Módulo IA Predictiva: incluir como bundle estratégico con descuento -20% (es el diferenciador clave vs NeuralCorp).\n• Professional Services: mantener tarifa estándar pero ofrecer 80h de fast-start gratuitas (valor percibido alto, coste contenido).\n• Support Premium: -10% primer año, precio lista año 2 y 3.\n• Add-on Analytics: descuento -25% para neutralizar la ventaja de bundling de SkyNet.\n• Forma de pago: 40/30/30 ya pactada con CFO – mantener.\n• Margen mínimo objetivo: 38% blended (no bajar bajo ninguna circunstancia sin aprobación Deal Desk).\n\nENTREGABLES:\n1. Quote en Revenue Cloud con líneas, descuentos y términos.\n2. Resumen ejecutivo 1 página para el CEO con valor neto y justificación de inversión.\n3. Comparativa visual vs propuestas conocidas de NeuralCorp / SkyNet.\n\nUrgencia ALTA – cierre previsto hoy 22-may-2026.',
    Status      = 'In Progress',
    Priority    = 'High',
    ActivityDate= Date.newInstance(2026, 5, 22),
    TaskSubtype = 'Task',
    WhatId      = OPPORTUNITY_ID,
    WhoId       = CONTACT_CEO,
    OwnerId     = OWNER_ID
));

// --- Insert ------------------------------------------------------------
insert events;
insert tasks;

System.debug('--- Seeded ' + events.size() + ' Events and ' + tasks.size() + ' Tasks on Opportunity ' + OPPORTUNITY_ID);
System.debug('--- Open Tasks: ' + [SELECT COUNT() FROM Task  WHERE WhatId = :OPPORTUNITY_ID AND IsClosed = false]);
System.debug('--- Completed Tasks: ' + [SELECT COUNT() FROM Task  WHERE WhatId = :OPPORTUNITY_ID AND IsClosed = true]);
System.debug('--- Events: ' + [SELECT COUNT() FROM Event WHERE WhatId = :OPPORTUNITY_ID]);
