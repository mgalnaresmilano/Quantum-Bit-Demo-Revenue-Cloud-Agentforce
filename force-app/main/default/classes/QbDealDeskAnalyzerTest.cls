@IsTest
private class QbDealDeskAnalyzerTest {

    private static void applyLineDiscount(Id quoteId, Decimal pct) {
        List<QuoteLineItem> qlis = [SELECT Id FROM QuoteLineItem WHERE QuoteId = :quoteId];
        for (QuoteLineItem qli : qlis) {
            qli.Discount = pct;
        }
        update qlis;
    }

    @TestSetup
    static void setup() {
        Account acc = new Account(Name = 'Test QB Deal Desk Account');
        insert acc;

        Opportunity opp = new Opportunity(
            Name = 'Test QuantumBit Complete Solution',
            AccountId = acc.Id,
            StageName = 'Prospecting',
            CloseDate = Date.today().addDays(30)
        );
        insert opp;

        Id stdPbId = Test.getStandardPricebookId();

        // QuantumBit catalog matching the Quote 1 for QuantumBit Complete Solution
        // shown in the demo (Quote 00000018). Bundle parent + Platform / API /
        // Automation / Maintenance / Services SKUs.
        List<Product2> products = new List<Product2>{
            new Product2(Name = 'QuantumBit Complete Solution', IsActive = true, ProductCode = 'QB-COMPLETE'),
            new Product2(Name = 'QB API Management', IsActive = true, ProductCode = 'QB-API-MGMT'),
            new Product2(Name = 'Professional Services', IsActive = true, ProductCode = 'QB-PS'),
            new Product2(Name = 'QuantumBit Essential', IsActive = true, ProductCode = 'QB-ESS'),
            new Product2(Name = 'Additional API', IsActive = true, ProductCode = 'QB-ADD-API'),
            new Product2(Name = 'Software Maintenance', IsActive = true, ProductCode = 'QB-MAINT'),
            new Product2(Name = 'QuantumBit Database', IsActive = true, ProductCode = 'QB-DB'),
            new Product2(Name = 'Additional Flows - QB', IsActive = true, ProductCode = 'QB-FLOWS')
        };
        insert products;

        List<PricebookEntry> pbes = new List<PricebookEntry>();
        Decimal[] prices = new Decimal[]{ 0.00, 12000.00, 250.00, 8500.00, 9500.00, 4300.00, 1000.00, 24000.00 };
        for (Integer i = 0; i < products.size(); i++) {
            pbes.add(new PricebookEntry(
                Pricebook2Id = stdPbId,
                Product2Id = products[i].Id,
                UnitPrice = prices[i],
                IsActive = true
            ));
        }
        insert pbes;

        Quote q = new Quote(
            Name = 'Quote 1 for QuantumBit Complete Solution',
            OpportunityId = opp.Id,
            Pricebook2Id = stdPbId,
            Status = 'Draft'
        );
        insert q;

        List<QuoteLineItem> qlis = new List<QuoteLineItem>();
        Decimal[] quantities = new Decimal[]{ 2, 1, 250, 2, 1, 1, 1, 5 };
        for (Integer i = 0; i < products.size(); i++) {
            qlis.add(new QuoteLineItem(
                QuoteId = q.Id,
                PricebookEntryId = pbes[i].Id,
                Quantity = quantities[i],
                UnitPrice = pbes[i].UnitPrice,
                Discount = 0
            ));
        }
        insert qlis;
    }

    @IsTest
    static void testAnalyzeQuoteWithHeaderDiscount() {
        Quote q = [SELECT Id FROM Quote
                   WHERE Name = 'Quote 1 for QuantumBit Complete Solution' LIMIT 1];
        // Quote.Discount is read-only in RLM; simulate header discount via lines.
        applyLineDiscount(q.Id, 2.5);

        QbDealDeskAnalyzer.ActionRequest req = new QbDealDeskAnalyzer.ActionRequest();
        req.quoteId = q.Id;

        Test.startTest();
        List<QbDealDeskAnalyzer.ActionResult> results = QbDealDeskAnalyzer.analyzeQuote(
            new List<QbDealDeskAnalyzer.ActionRequest>{ req }
        );
        Test.stopTest();

        System.assertEquals(1, results.size(), 'Should return exactly one result');
        String analysis = results[0].analysisResult;
        System.assert(analysis.contains('Summary of Revenue Metrics'), 'Should contain summary header');
        System.assert(analysis.contains('QuantumBit'),
            'Should be QuantumBit-flavored narrative');
        System.assert(analysis.contains('Sub-category breakdown'),
            'Should include sub-category breakdown');
        System.assert(analysis.contains('Commission Impact'), 'Should contain commission section');
        System.assert(analysis.contains('Deal Desk Recommendations'),
            'Should mention the related list');
        System.assert(analysis.contains('Would you like me to apply'), 'Should ask to apply');

        List<DealDesk_Recommendation__c> recs = [
            SELECT Id, Category__c, Sub_Category__c, Strategy__c, Reason__c,
                   Current_Discount__c, Recommended_Discount__c,
                   Net_Increase__c, Applied__c, Product_Name__c
            FROM DealDesk_Recommendation__c
            WHERE Quote__c = :q.Id
        ];
        System.assert(!recs.isEmpty(), 'Should have created recommendations');
        System.assert(recs.size() <= 8, 'Should never exceed MAX_RECOMMENDATIONS = 8');

        Set<String> strategies = new Set<String>();
        Set<String> categories = new Set<String>();
        Set<String> subCategories = new Set<String>();
        for (DealDesk_Recommendation__c rec : recs) {
            System.assertEquals(false, rec.Applied__c, 'Recommendations should not be applied yet');
            System.assert(String.isNotBlank(rec.Strategy__c),
                'Every recommendation must carry a Strategy');
            System.assert(String.isNotBlank(rec.Reason__c),
                'Every recommendation must carry a Reason explaining the recommendation');
            System.assert(String.isNotBlank(rec.Sub_Category__c),
                'Every recommendation must have a Sub Category');
            strategies.add(rec.Strategy__c);
            categories.add(rec.Category__c);
            subCategories.add(rec.Sub_Category__c);
        }
        System.assert(strategies.size() >= 2,
            'Multi-strategy engine should produce at least 2 different strategies');
        System.assert(categories.contains('ARR') || categories.contains('OneTime'),
            'Should classify QuantumBit SKUs into ARR / OneTime categories');

        Quote updatedQuote = [
            SELECT ARR_Comments__c, MRR_Comments__c, One_Time_Charge_Comments__c, Commission_Comments__c
            FROM Quote WHERE Id = :q.Id
        ];
        System.assert(String.isNotBlank(updatedQuote.ARR_Comments__c),
            'ARR comments should be populated for QuantumBit subscriptions');
        System.assert(String.isNotBlank(updatedQuote.One_Time_Charge_Comments__c),
            'One Time comments should be populated for QuantumBit Professional Services');
        System.assert(String.isNotBlank(updatedQuote.Commission_Comments__c),
            'Commission comments should be populated');
    }

    @IsTest
    static void testAnalyzeQuoteAlwaysHasRecommendations() {
        // Hero Pricing / Platform Floor / Maintenance Anchor trigger on product
        // attributes alone, so the analyzer must always create recommendations.
        Quote q = [SELECT Id FROM Quote
                   WHERE Name = 'Quote 1 for QuantumBit Complete Solution' LIMIT 1];

        QbDealDeskAnalyzer.ActionRequest req = new QbDealDeskAnalyzer.ActionRequest();
        req.quoteId = q.Id;

        Test.startTest();
        QbDealDeskAnalyzer.analyzeQuote(new List<QbDealDeskAnalyzer.ActionRequest>{ req });
        Test.stopTest();

        Integer recCount = [SELECT COUNT()
                            FROM DealDesk_Recommendation__c
                            WHERE Quote__c = :q.Id];
        System.assert(recCount > 0,
            'The QuantumBit analyzer must create recommendations even with zero discount '
            + '(Multi-Year Commitment / Hero Pricing fire on product attributes).');
    }

    @IsTest
    static void testAnalyzeQuoteNoId() {
        Test.startTest();
        List<QbDealDeskAnalyzer.ActionResult> results = QbDealDeskAnalyzer.analyzeQuote(
            new List<QbDealDeskAnalyzer.ActionRequest>()
        );
        Test.stopTest();

        System.assertEquals(1, results.size());
        System.assert(results[0].analysisResult.contains('Error'),
            'Should return error for empty input');
    }

    @IsTest
    static void testApplyRecommendations() {
        Quote q = [SELECT Id FROM Quote
                   WHERE Name = 'Quote 1 for QuantumBit Complete Solution' LIMIT 1];
        applyLineDiscount(q.Id, 2.5);

        QbDealDeskAnalyzer.ActionRequest analyzeReq = new QbDealDeskAnalyzer.ActionRequest();
        analyzeReq.quoteId = q.Id;
        QbDealDeskAnalyzer.analyzeQuote(new List<QbDealDeskAnalyzer.ActionRequest>{ analyzeReq });

        List<DealDesk_Recommendation__c> recsBefore = [
            SELECT Id, Applied__c FROM DealDesk_Recommendation__c WHERE Quote__c = :q.Id
        ];
        System.assert(!recsBefore.isEmpty(), 'Recommendations should exist before apply');

        QbDealDeskApplyRecommendations.ActionRequest applyReq = new QbDealDeskApplyRecommendations.ActionRequest();
        applyReq.quoteId = q.Id;

        Test.startTest();
        List<QbDealDeskApplyRecommendations.ActionResult> results = QbDealDeskApplyRecommendations.applyRecommendations(
            new List<QbDealDeskApplyRecommendations.ActionRequest>{ applyReq }
        );
        Test.stopTest();

        System.assertEquals(1, results.size());
        System.assert(results[0].confirmationMessage.contains('successfully applied'),
            'Should confirm successful apply');
        System.assert(results[0].confirmationMessage.contains('Applied recommended discounts to'),
            'Should report number of lines applied');

        List<DealDesk_Recommendation__c> recsAfter = [
            SELECT Id, Applied__c FROM DealDesk_Recommendation__c
            WHERE Quote__c = :q.Id AND Applied__c = true
        ];
        System.assertEquals(recsBefore.size(), recsAfter.size(),
            'All recommendations should be marked as applied');
    }

    @IsTest
    static void testApplyRecommendationsNoId() {
        Test.startTest();
        List<QbDealDeskApplyRecommendations.ActionResult> results = QbDealDeskApplyRecommendations.applyRecommendations(
            new List<QbDealDeskApplyRecommendations.ActionRequest>()
        );
        Test.stopTest();

        System.assertEquals(1, results.size());
        System.assert(results[0].confirmationMessage.contains('Error'),
            'Should return error for empty input');
    }

    @IsTest
    static void testApplyRecommendationsNoPending() {
        Quote q = [SELECT Id FROM Quote
                   WHERE Name = 'Quote 1 for QuantumBit Complete Solution' LIMIT 1];

        QbDealDeskApplyRecommendations.ActionRequest req = new QbDealDeskApplyRecommendations.ActionRequest();
        req.quoteId = q.Id;

        Test.startTest();
        List<QbDealDeskApplyRecommendations.ActionResult> results = QbDealDeskApplyRecommendations.applyRecommendations(
            new List<QbDealDeskApplyRecommendations.ActionRequest>{ req }
        );
        Test.stopTest();

        System.assertEquals(1, results.size());
        System.assert(results[0].confirmationMessage.contains('No pending recommendations'),
            'Should indicate no pending recs');
    }

    @IsTest
    static void testReanalyzeClearsOldRecommendations() {
        Quote q = [SELECT Id FROM Quote
                   WHERE Name = 'Quote 1 for QuantumBit Complete Solution' LIMIT 1];
        applyLineDiscount(q.Id, 2.5);

        QbDealDeskAnalyzer.ActionRequest req = new QbDealDeskAnalyzer.ActionRequest();
        req.quoteId = q.Id;

        QbDealDeskAnalyzer.analyzeQuote(new List<QbDealDeskAnalyzer.ActionRequest>{ req });
        Integer firstRunCount = [SELECT COUNT()
                                 FROM DealDesk_Recommendation__c WHERE Quote__c = :q.Id];

        Test.startTest();
        QbDealDeskAnalyzer.analyzeQuote(new List<QbDealDeskAnalyzer.ActionRequest>{ req });
        Test.stopTest();

        Integer secondRunCount = [SELECT COUNT()
                                  FROM DealDesk_Recommendation__c WHERE Quote__c = :q.Id];
        System.assertEquals(firstRunCount, secondRunCount,
            'Re-analysis should replace old recommendations, not duplicate');
    }
}
