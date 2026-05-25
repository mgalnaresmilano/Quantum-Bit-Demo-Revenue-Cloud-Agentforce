public with sharing class QbNextBestActionController {

    @AuraEnabled
    public static Id createOpportunityForNBA(Id accountId, String nbaKey) {
        Account acc = [SELECT Id, Name, OwnerId FROM Account WHERE Id = :accountId LIMIT 1];
        Id stdPB = [SELECT Id FROM Pricebook2 WHERE IsStandard = true LIMIT 1].Id;

        Map<String, NBAConfig> configs = getNBAConfigs();
        NBAConfig cfg = configs.get(nbaKey);
        if (cfg == null) {
            throw new AuraHandledException('Recomendación no válida: ' + nbaKey);
        }

        Opportunity opp = new Opportunity(
            Name = acc.Name + ' - ' + cfg.oppName,
            AccountId = accountId,
            StageName = 'Proposal/Price Quote',
            CloseDate = Date.today().addDays(45),
            Amount = cfg.estimatedAmount,
            Pricebook2Id = stdPB,
            NextStep = cfg.nextStep,
            OwnerId = acc.OwnerId
        );
        insert opp;
        return opp.Id;
    }

    @AuraEnabled
    public static Id placeQuoteForNBA(Id opportunityId, Id accountId, String nbaKey) {
        Id stdPB = [SELECT Id FROM Pricebook2 WHERE IsStandard = true LIMIT 1].Id;

        Map<String, NBAConfig> configs = getNBAConfigs();
        NBAConfig cfg = configs.get(nbaKey);
        if (cfg == null) {
            throw new AuraHandledException('Recomendación no válida: ' + nbaKey);
        }

        Contact primaryContact;
        List<Contact> contacts = [
            SELECT Id FROM Contact
            WHERE AccountId = :accountId
            ORDER BY CreatedDate
            LIMIT 1
        ];
        if (!contacts.isEmpty()) {
            primaryContact = contacts[0];
        }

        Map<String, Product2> prodMap = new Map<String, Product2>();
        for (Product2 p : [SELECT Id, Name FROM Product2 WHERE Name IN :cfg.productNames AND IsActive = true]) {
            prodMap.put(p.Name, p);
        }

        Map<Id, PricebookEntry> pbeMap = new Map<Id, PricebookEntry>();
        for (PricebookEntry pbe : [SELECT Id, Product2Id, UnitPrice, ProductSellingModelId,
                ProductSellingModel.SellingModelType
                FROM PricebookEntry WHERE Pricebook2Id = :stdPB
                AND Product2Id IN :prodMap.values() AND IsActive = true
                ORDER BY Product2Id]) {
            if (pbeMap.containsKey(pbe.Product2Id)) continue;
            Boolean isOneTime = (pbe.ProductSellingModelId == null)
                || (pbe.ProductSellingModel.SellingModelType == 'OneTime');
            if (isOneTime) {
                pbeMap.put(pbe.Product2Id, pbe);
            }
        }

        PlaceQuote.RecordResource quoteRecord = new
            PlaceQuote.RecordResource(Quote.getSObjectType(), 'POST');
        Map<String, Object> quoteFields = new Map<String, Object>{
            'Name' => cfg.quoteName,
            'OpportunityId' => opportunityId,
            'Pricebook2Id' => stdPB,
            'Status' => 'Draft',
            'ExpirationDate' => String.valueOf(Date.today().addDays(45)),
            'Description' => cfg.quoteDescription,
            'QuoteAccountId' => accountId
        };
        if (primaryContact != null) {
            quoteFields.put('ContactId', primaryContact.Id);
        }
        quoteRecord.fieldValues = quoteFields;

        List<PlaceQuote.RecordWithReferenceRequest> allRecords =
            new List<PlaceQuote.RecordWithReferenceRequest>();
        allRecords.add(new PlaceQuote.RecordWithReferenceRequest('refQuote', quoteRecord));

        Integer lineIdx = 0;
        for (Integer i = 0; i < cfg.productNames.size(); i++) {
            String pName = cfg.productNames[i];
            Integer qty = (i < cfg.quantities.size()) ? cfg.quantities[i] : 10;
            Product2 prod = prodMap.get(pName);
            if (prod == null) continue;
            PricebookEntry pbe = pbeMap.get(prod.Id);
            if (pbe == null) continue;

            Decimal discount = cfg.discount != null ? cfg.discount : 0;

            PlaceQuote.RecordResource qliRecord = new
                PlaceQuote.RecordResource(QuoteLineItem.getSObjectType(), 'POST');
            qliRecord.fieldValues = new Map<String, Object>{
                'QuoteId' => '@{refQuote.id}',
                'Product2Id' => prod.Id,
                'PricebookEntryId' => pbe.Id,
                'Quantity' => String.valueOf(qty) + '.0',
                'UnitPrice' => String.valueOf(pbe.UnitPrice)
            };

            lineIdx++;
            String qliRef = 'refQLI' + lineIdx;
            allRecords.add(new PlaceQuote.RecordWithReferenceRequest(qliRef, qliRecord));

            if (discount > 0) {
                PlaceQuote.RecordResource adjRecord = new
                    PlaceQuote.RecordResource(QuoteLinePriceAdjustment.getSObjectType(), 'POST');
                adjRecord.fieldValues = new Map<String, Object>{
                    'QuoteLineItemId' => '@{' + qliRef + '.id}',
                    'AdjustmentType' => 'AdjustmentPercentage',
                    'AdjustmentValue' => String.valueOf(-discount),
                    'AdjustmentSource' => 'Discretionary',
                    'AdjustmentAmountScope' => 'Unit',
                    'Description' => 'Dto. QuantumBit IA ' + (Integer)discount + '%',
                    'Priority' => '1'
                };
                allRecords.add(new PlaceQuote.RecordWithReferenceRequest(
                    'refAdj' + lineIdx, adjRecord));
            }
        }

        PlaceQuote.GraphRequest graph = new PlaceQuote.GraphRequest('qbNba', allRecords);

        PlaceQuote.PricingPreferenceEnum pricingPref =
            PlaceQuote.PricingPreferenceEnum.System;
        PlaceQuote.ConfigurationInputEnum configPref =
            PlaceQuote.ConfigurationInputEnum.Skip;
        PlaceQuote.ConfigurationOptionsInput configOpts =
            new PlaceQuote.ConfigurationOptionsInput();

        PlaceQuote.PlaceQuoteResponse resp =
            PlaceQuote.PlaceQuoteRLMApexProcessor.execute(
                pricingPref, graph, configPref, configOpts);

        if (!resp.success) {
            String errMsg = 'Place Quote failed';
            if (resp.responseError != null && !resp.responseError.isEmpty()) {
                errMsg += ': ' + JSON.serialize(resp.responseError);
            }
            throw new AuraHandledException(errMsg);
        }

        return Id.valueOf(resp.quoteId);
    }

    private static Map<String, NBAConfig> getNBAConfigs() {
        Map<String, NBAConfig> configs = new Map<String, NBAConfig>();

        // ─── Pack 1: Datacenter Compute Refresh ─────────────────────────
        // Cross-sell pair más fuerte del dashboard QB: Xeon → 128GB LRDIMM (81% conv.)
        // + Q-Drive NVX 8TB y QB-NetLink 100G Ultra para refresh completo Tier-3.
        NBAConfig nba1 = new NBAConfig();
        nba1.oppName = 'Datacenter Compute Refresh';
        nba1.quoteName = 'Datacenter Compute Refresh - QuantumBit AI Recommendation';
        nba1.quoteDescription = 'Presupuesto generado por QuantumBit AI. Cross-sell de hardware compute Tier-3: Intel Xeon Platinum 8360Y, 128GB LRDIMM, Q-Drive NVX 8TB y QB-NetLink 100G Ultra. Basado en el cross-sell pair Xeon → LRDIMM con 81% conversion rate y la oportunidad de Datacenter Refresh confirmada para Q3.';
        nba1.estimatedAmount = 182000;
        nba1.nextStep = 'Validar BOM con el equipo de Infrastructure y solicitar slot de instalación en Datacenter';
        nba1.productNames = new List<String>{
            'Intel Xeon Platinum 8360Y', '128GB LRDIMM',
            'Q-Drive NVX 8TB', 'QB-NetLink 100G Ultra'
        };
        nba1.quantities = new List<Integer>{24, 96, 64, 28};
        nba1.discount = 8;
        configs.put('datacenter_compute', nba1);

        // ─── Pack 2: Enterprise GenAI Platform Stack ────────────────────
        // QuantumBit Enterprise bundle (Database + Gen AI + API Mgmt + Premium)
        // bate +45% YoY en el dashboard. Aquí lo activamos como NBA software.
        NBAConfig nba2 = new NBAConfig();
        nba2.oppName = 'Enterprise GenAI Platform Stack';
        nba2.quoteName = 'GenAI Platform Stack - QuantumBit AI Recommendation';
        nba2.quoteDescription = 'Presupuesto generado por QuantumBit AI. Cross-sell del stack GenAI Enterprise: QuantumBit Database, Gen AI License, API Management Solution y vSphere Enterprise. Basado en la iniciativa GenAI confirmada en Q1, presupuesto IT modernization aprobado y el bundle QuantumBit Enterprise creciendo +45% YoY.';
        nba2.estimatedAmount = 150000;
        nba2.nextStep = 'Coordinar con Solutions Architect un workshop de arquitectura GenAI y dimensionado de seats';
        nba2.productNames = new List<String>{
            'QuantumBit Database', 'QuantumBit Gen AI License',
            'QB API Management Solution', 'vSphere Enterprise'
        };
        nba2.quantities = new List<Integer>{24, 18, 12, 48};
        nba2.discount = 10;
        configs.put('enterprise_genai', nba2);

        // ─── Pack 3: Resilience & Power Stack ───────────────────────────
        // Compliance ISO 27001 + SLA uptime 99.99%. Cross-sell pair
        // QuantumShell Rack → QB-PowerSafe 2000D del dashboard (52% conv.).
        NBAConfig nba3 = new NBAConfig();
        nba3.oppName = 'Resilience & Power Stack';
        nba3.quoteName = 'Resilience Power Stack - QuantumBit AI Recommendation';
        nba3.quoteDescription = 'Presupuesto generado por QuantumBit AI. Cross-sell de infraestructura de resiliencia: QB-PowerSafe 2000D UPS, QuantumShell 10U Rack, QB-PowerCore 800S y QB-RAIDForce 500. Basado en la auditoría ISO 27001 prevista en Q2, el SLA de uptime 99.99% del cliente y el cross-sell pair QuantumShell Rack → QB-PowerSafe 2000D con 52% conversion rate.';
        nba3.estimatedAmount = 88000;
        nba3.nextStep = 'Enviar muestras de QuantumShell Rack y datasheet de PowerSafe 2000D al equipo de Compliance';
        nba3.productNames = new List<String>{
            'QB-PowerSafe 2000D UPS', 'QuantumShell 10U Rack',
            'QB-PowerCore 800S', 'QB-RAIDForce 500'
        };
        nba3.quantities = new List<Integer>{18, 8, 32, 26};
        nba3.discount = 5;
        configs.put('resilience_power', nba3);

        return configs;
    }

    private class NBAConfig {
        public String oppName;
        public String quoteName;
        public String quoteDescription;
        public Decimal estimatedAmount;
        public String nextStep;
        public List<String> productNames;
        public List<Integer> quantities;
        public Decimal discount;
    }
}
