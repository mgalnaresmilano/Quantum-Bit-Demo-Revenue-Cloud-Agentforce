# QuantumBit Demo · Revenue Cloud + Agentforce

Demo end-to-end de **Revenue Cloud + Agentforce** para la cuenta ficticia
**QuantumBit** (subsidiaria de SmartBytes). Empaqueta los artefactos que
hemos desarrollado sobre la org `vscodeOrg`:

- **Agentforce agent** `QB Deal Desk Agent` (NGA / Agent Builder 2.0) con
  planner topics para análisis de Deal Desk, recomendaciones de catálogo y
  next-best-action de quote/contract.
- **Apex backend** que automatiza la creación de contratos al pasar una
  oportunidad QuantumBit a `Closed Won`, generando un `ContractDocumentVersion`
  con el template `QuantumBitMSA` (azul corporativo `#173A67`) y 12 cláusulas
  asociadas clonadas del MSA Feedzai.
- **LWCs** para Quote Dashboard, Product Catalog Assistant y Next Best Action,
  pensadas para ser invocadas tanto desde Lightning como desde el agente.
- **Scripts** Python + Apex anónimos para:
  - Clonar el `.docx` `FeedzaiMSA` y publicar `QuantumBitMSA` (logo +
    paleta QuantumBit, sin morados).
  - Crear el `DocumentTemplate`, las 12 `DocumentClause` QuantumBit y sus
    `DocumentAuthoredContent` (necesarios para que la related list
    "Associated Clauses" del Contract aparezca poblada).
  - Sembrar la oportunidad de demo `QuantumBit Complete Solution` con
    actividades, stock y datos de precio en USD.
- **Permission sets** que conceden al usuario demo acceso al agente, a los
  custom fields QuantumBit y al objeto `Stock__c` en `Product2`.

## Requisitos previos en la org destino

1. **Revenue Cloud** habilitado (Lifecycle Management + Contracts CLM).
2. **Agentforce / EinsteinGpt** habilitado, con `AgentPlatform` activado.
3. Plantilla `FeedzaiMSA` (`DocumentTemplate` con su ContentDocument `.docx`)
   ya cargada — el clonado parte de ella.
4. Brand `LEXTHEMINGQuantumBit` desplegado (logo + color `#173A67`).
5. Cuenta `Acme` y oportunidad `QuantumBit Complete Solution` existentes
   (los scripts apuntan al Opp Id `006g8000002mqnxAAA` por defecto;
   ajusta el `TEMPLATE_BY_OPP_ID` de `OpportunityToContractService` si
   tu Id es distinto).

## Despliegue

```bash
# 1) Desplegar metadata SFDX
sf project deploy start \
  --target-org <tuOrg> \
  --source-dir force-app \
  --test-level RunSpecifiedTests \
  --tests OpportunityToContractServiceTest QbDealDeskAnalyzerTest

# 2) Crear el .docx QuantumBitMSA (clona Feedzai + re-brandea)
python3 scripts/clm/clone_feedzai_msa_to_quantumbit.py \
  --target-org <tuOrg> \
  --output /tmp/QuantumBitMSA.docx --force

# 3) Registrar el DocumentTemplate + cláusulas + asociaciones
sf apex run --target-org <tuOrg> --file scripts/apex/clm/createQuantumBitMSATemplate.apex
sf apex run --target-org <tuOrg> --file scripts/apex/clm/seedQuantumBitClauses.apex
sf apex run --target-org <tuOrg> --file scripts/apex/clm/seedQuantumBitAuthoredContent.apex

# 4) (Opcional) Preparar datos de demo
sf apex run --target-org <tuOrg> --file scripts/apex/switchAcmeQbOppToUSD.apex
sf apex run --target-org <tuOrg> --file scripts/apex/populateQbPowerCoreStock.apex
sf apex run --target-org <tuOrg> --file scripts/apex/enrichQbCompleteSolutionOpp.apex
sf apex run --target-org <tuOrg> --file scripts/apex/demo/seedQuantumBitOpportunityActivities.apex

# 5) Asignar permission sets
sf org assign permset --target-org <tuOrg> --name QB_Deal_Desk_Agent --name QuantumBit_Custom_Fields

# 6) Smoke test E2E (Opp Negotiation → Closed Won → Contract + CDV)
sf apex run --target-org <tuOrg> --file scripts/apex/demo/testQuantumBitContractGeneration.apex
```

## Componentes principales

### Apex

| Clase / Trigger | Responsabilidad |
|---|---|
| `OpportunityCloseWonToContractTrigger` | Trigger `after update` que dispara la creación de contrato cuando una Opp pasa a `Closed Won`. |
| `OpportunityToContractService` | Crea el `Contract` (StartDate=hoy, EndDate=+1 año, Term=12 m), agrupa por template y encola la generación. Mapea Opp Id → `QuantumBitMSA` o `FeedzaiMSA`. |
| `GenerateContractDocumentQueueable` | Job asíncrono que inserta `ContractDocumentVersion` y lanza `DocumentGenerationProcess` con el template resuelto. |
| `QbDealDeskAnalyzer` | Lógica del Deal Desk: scoring de deals + sugerencias. Invocable desde el agent o desde LWC. |
| `QbCatalogAssistantController` | Backend del LWC `qbProductCatalogAssistant`. |
| `QbNextBestActionController` | Backend del LWC `qbNextBestAction`. |
| `QbDealDeskApplyRecommendations` | Aplica las recomendaciones del Deal Desk a la Quote. |
| `QuoteSendForSignatureController` | Llamado desde el quick action `Quote.Send_for_Signature` (avanza Quote + sincroniza Opp). |

### Agentforce

`force-app/main/default/bots/QB_Deal_Desk_Agent/` + planner bundle homónimo
en `genAiPlannerBundles/`.

### LWCs

- `qbQuoteDashboard` — Dashboard de la quote con KPIs + acciones rápidas.
- `qbProductCatalogAssistant` — Asistente conversacional para añadir
  productos al carrito.
- `qbNextBestAction` — Sugerencias contextuales del agente.

### Scripts

- `scripts/clm/clone_feedzai_msa_to_quantumbit.py` — Descarga el `.docx`
  Feedzai vigente en la org, sustituye textos `Feedzai → QuantumBit`,
  cambia logo por `RLM_quantum_bit_logo`, mapea colores `5B21B6 → 173A67`
  y `1E1B4B → 0E2342`, y sube el resultado como nueva versión del
  `ContentDocument` `QuantumBitMSA`.
- `scripts/apex/clm/createQuantumBitMSATemplate.apex` — Crea el
  `DocumentTemplate` + `DocumentTemplateContentDoc`. Idempotente.
- `scripts/apex/clm/seedQuantumBitClauses.apex` — Crea 12
  `DocumentClauseSet` + 12 `DocumentClause` QuantumBit (clonadas de Feedzai
  con `Status='Active'`).
- `scripts/apex/clm/seedQuantumBitAuthoredContent.apex` — Inserta los 12
  `DocumentAuthoredContent` que enlazan el template QuantumBitMSA con sus
  cláusulas (sin esto la related list "Associated Clauses" queda vacía).
- `scripts/apex/demo/testQuantumBitContractGeneration.apex` — Smoke test
  E2E que resetea la Opp, la pasa a Closed Won y verifica
  Contract + CDV + DocumentGenerationProcess.

## Licencia

Demo interna. No redistribuir.
