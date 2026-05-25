public with sharing class QbDealDeskAnalyzer {

    // === QuantumBit Deal Desk policy ========================================
    // QuantumBit sells a SaaS / API platform. Effective discount = header
    // discount + line discount. Subscription products are tightly controlled;
    // professional services tolerate a larger band; the bundle itself is
    // never discounted at parent level (value sits on components).
    private static final Decimal ARR_DISCOUNT_THRESHOLD = 15.0;
    private static final Decimal MRR_DISCOUNT_THRESHOLD = 12.0;
    private static final Decimal ONETIME_DISCOUNT_THRESHOLD = 10.0;

    private static final Decimal ARR_RECOMMENDED_DISCOUNT = 7.5;
    private static final Decimal MRR_RECOMMENDED_DISCOUNT = 6.0;
    private static final Decimal ONETIME_RECOMMENDED_DISCOUNT = 5.0;

    // Volume thresholds tuned to the QuantumBit catalog.
    private static final Decimal API_VOLUME_THRESHOLD = 100;        // Additional API units / endpoints
    private static final Decimal SERVICES_VOLUME_THRESHOLD = 200;   // Professional Services hours
    private static final Decimal AUTOMATION_VOLUME_THRESHOLD = 3;   // Additional Flows packs

    // SaaS commission rate for QuantumBit reps.
    private static final Decimal COMMISSION_PAYOUT_RATE = 9.5;
    private static final Decimal CURRENT_ATTAINMENT = 52.0;

    // Maximum recommendations created per analysis (keeps the demo focused).
    private static final Integer MAX_RECOMMENDATIONS = 8;

    public class ActionRequest {
        @InvocableVariable(required=true description='The Salesforce Record ID of the QuantumBit Quote to analyze')
        public Id quoteId;
    }

    public class ActionResult {
        @InvocableVariable(description='The detailed analysis summary with ARR/MRR/OneTime revenue metrics, recommendations, and commission impact')
        public String analysisResult;
    }

    @InvocableMethod(
        label='QB Score Quote for Deal Desk'
        description='Performs a QuantumBit Deal Desk review on a Quote: classifies SaaS lines (Platform / API / Automation / Maintenance / Services / Bundle), evaluates effective discount, applies multi-strategy recommendations (Multi-Year Commitment, Hero Pricing, Volume Bonus, Platform Floor, Services Margin, Maintenance Anchor, Header Reallocation, Bundle Optimization, Compliance), creates DealDesk Recommendation records on the Deal Desk Recommendations related list, updates the Deal Desk Analysis Breakdown comments on the Quote, calculates commission impact, and returns a detailed analysis summary. Use when user says score my QuantumBit quote, review this quote, or analyze discounts on QB Complete Solution.'
    )
    public static List<ActionResult> analyzeQuote(List<ActionRequest> requests) {
        List<ActionResult> results = new List<ActionResult>();
        if (requests == null || requests.isEmpty() || requests[0].quoteId == null) {
            ActionResult r = new ActionResult();
            r.analysisResult = 'Error: No Quote ID provided.';
            results.add(r);
            return results;
        }

        Id quoteId = requests[0].quoteId;

        Quote q = [
            SELECT Id, QuoteNumber, GrandTotal, TotalPrice, Subtotal, Discount, Name
            FROM Quote
            WHERE Id = :quoteId
            LIMIT 1
        ];

        List<QuoteLineItem> lineItems = queryLineItems(quoteId);

        if (lineItems.isEmpty()) {
            ActionResult r = new ActionResult();
            r.analysisResult = 'No quote line items found for this quote.';
            results.add(r);
            return results;
        }

        // Wipe previous recommendations so re-analysis is idempotent.
        delete [SELECT Id FROM DealDesk_Recommendation__c WHERE Quote__c = :quoteId];

        Decimal headerDiscount = q.Discount != null ? q.Discount : 0;

        List<LineAnalysis> allLines = new List<LineAnalysis>();
        for (QuoteLineItem qli : lineItems) {
            allLines.add(buildLineAnalysis(qli, headerDiscount));
        }

        List<DealDesk_Recommendation__c> recommendations = generateRecommendations(
            quoteId, allLines, headerDiscount
        );

        if (recommendations.size() > MAX_RECOMMENDATIONS) {
            recommendations = capRecommendations(recommendations);
        }

        if (!recommendations.isEmpty()) {
            insert recommendations;
        }

        Decimal totalIncreaseIfFollowed = 0;
        for (DealDesk_Recommendation__c rec : recommendations) {
            totalIncreaseIfFollowed += (rec.Net_Increase__c != null ? rec.Net_Increase__c : 0);
        }

        // Build narrative comments split by ARR / MRR / OneTime categories.
        Map<String, List<LineAnalysis>> byCategory = groupByCategory(allLines);
        Map<String, List<LineAnalysis>> bySub = groupBySubCategory(allLines);

        String arrComment = buildCategoryNarrative('ARR', byCategory.get('ARR'), bySub, headerDiscount, recommendations);
        String mrrComment = buildCategoryNarrative('MRR', byCategory.get('MRR'), bySub, headerDiscount, recommendations);
        String oneTimeComment = buildCategoryNarrative('OneTime', byCategory.get('OneTime'), bySub, headerDiscount, recommendations);

        Decimal currentQuoteTotal = q.GrandTotal != null
            ? q.GrandTotal
            : (q.TotalPrice != null ? q.TotalPrice : 0);
        Decimal newQuoteTotal = currentQuoteTotal + totalIncreaseIfFollowed;
        Decimal quotaTarget = currentQuoteTotal > 0 ? currentQuoteTotal / (CURRENT_ATTAINMENT / 100.0) : 1;
        Decimal newAttainment = (newQuoteTotal / quotaTarget * 100).setScale(1);
        Decimal currentCommission = (currentQuoteTotal * COMMISSION_PAYOUT_RATE / 100).setScale(2);
        Decimal newCommission = (newQuoteTotal * COMMISSION_PAYOUT_RATE / 100).setScale(2);

        String commissionComment = 'Current quote total amount is USD ' + currentQuoteTotal.setScale(2).format()
            + '. With current attainment at ' + CURRENT_ATTAINMENT.setScale(1) + '% toward SaaS quota, '
            + 'payout remains at ' + COMMISSION_PAYOUT_RATE + '%. The current commission on this quote equals USD '
            + currentCommission.format() + '.\n'
            + '- Revised Commission Calculation (with Recommendations): The new quote total amount after recommendations is USD '
            + newQuoteTotal.setScale(2).format() + '. New attainment would be ' + newAttainment + '%, so payout remains at '
            + COMMISSION_PAYOUT_RATE + '%. The revised commission on this quote equals USD ' + newCommission.format() + '.';

        update new Quote(
            Id = quoteId,
            ARR_Comments__c = arrComment,
            MRR_Comments__c = mrrComment,
            One_Time_Charge_Comments__c = oneTimeComment,
            Commission_Comments__c = commissionComment
        );

        String summary = buildChatSummary(
            allLines, byCategory, bySub, recommendations, totalIncreaseIfFollowed,
            currentQuoteTotal, newQuoteTotal, CURRENT_ATTAINMENT, newAttainment,
            currentCommission, newCommission, headerDiscount
        );

        ActionResult ar = new ActionResult();
        ar.analysisResult = summary;
        results.add(ar);
        return results;
    }

    // === Query ==============================================================
    private static List<QuoteLineItem> queryLineItems(Id quoteId) {
        String soql = 'SELECT Id, Product2.Name, Product2.ProductCode, Quantity, '
            + 'ListPrice, UnitPrice, Discount, TotalPrice, '
            + 'PricebookEntry.ProductSellingModel.SellingModelType '
            + 'FROM QuoteLineItem WHERE QuoteId = :quoteId '
            + 'ORDER BY TotalPrice DESC NULLS LAST';
        return Database.query(soql);
    }

    private static LineAnalysis buildLineAnalysis(QuoteLineItem qli, Decimal headerDiscount) {
        LineAnalysis la = new LineAnalysis();
        la.lineItemId = qli.Id;
        la.productName = qli.Product2 != null ? qli.Product2.Name : '(unknown)';
        la.productCode = qli.Product2 != null ? qli.Product2.ProductCode : '';
        la.quantity = qli.Quantity != null ? qli.Quantity : 0;
        la.listPrice = qli.ListPrice != null ? qli.ListPrice : 0;
        la.unitPrice = qli.UnitPrice != null ? qli.UnitPrice : 0;
        la.lineDiscount = qli.Discount != null ? qli.Discount : 0;
        la.effectiveDiscount = la.lineDiscount + headerDiscount;
        la.netTotal = qli.TotalPrice != null ? qli.TotalPrice : 0;
        la.sellingModelType = (qli.PricebookEntry != null
            && qli.PricebookEntry.ProductSellingModel != null)
            ? qli.PricebookEntry.ProductSellingModel.SellingModelType
            : null;
        la.subCategory = subCategorize(la.productName);
        la.category = categorize(la.subCategory, la.sellingModelType);
        la.isHero = isHeroProduct(la.productName, la.subCategory);
        la.isBundleParent = (la.subCategory == 'Bundle' && la.listPrice == 0);
        return la;
    }

    private static String subCategorize(String productName) {
        String n = productName != null ? productName.toLowerCase() : '';
        if (n.contains('complete solution') || n.contains('complete s')) {
            return 'Bundle';
        }
        if (n.contains('flow')) {
            return 'Automation';
        }
        if (n.contains('api')) {
            return 'API';
        }
        if (n.contains('professional service') || n.contains('services')) {
            return 'Services';
        }
        if (n.contains('maintenance') || n.contains('support')) {
            return 'Maintenance';
        }
        if (n.contains('database') || n.contains('db')) {
            return 'Platform';
        }
        if (n.contains('essential') || n.contains('quantumbit')) {
            return 'Platform';
        }
        return 'Platform';
    }

    private static String categorize(String subCategory, String sellingModelType) {
        if (sellingModelType != null) {
            String s = sellingModelType.toLowerCase();
            if (s.contains('term') || s.contains('subscription')) {
                return 'ARR';
            }
            if (s.contains('evergreen')) {
                return 'MRR';
            }
            if (s.contains('onetime') || s.contains('one time') || s.contains('one-time')) {
                return 'OneTime';
            }
        }
        // Heuristic fallback for QuantumBit catalog when selling model is empty.
        if (subCategory == 'Services') {
            return 'OneTime';
        }
        if (subCategory == 'Bundle' || subCategory == 'Platform'
            || subCategory == 'API' || subCategory == 'Automation'
            || subCategory == 'Maintenance') {
            return 'ARR';
        }
        return 'ARR';
    }

    private static Boolean isHeroProduct(String productName, String subCategory) {
        String n = productName != null ? productName.toLowerCase() : '';
        // Core platform SKUs are the lifetime-value anchors and should not be
        // discounted: QuantumBit Essential, Complete Solution, Additional Flows.
        if (subCategory == 'Bundle') return true;
        if (n.contains('essential')) return true;
        if (n.contains('complete')) return true;
        if (n.contains('additional flow') || n.contains('flow')) return true;
        return false;
    }

    // === Recommendation engine ==============================================
    private static List<DealDesk_Recommendation__c> generateRecommendations(
        Id quoteId, List<LineAnalysis> lines, Decimal headerDiscount
    ) {
        List<DealDesk_Recommendation__c> recs = new List<DealDesk_Recommendation__c>();

        for (LineAnalysis la : lines) {
            // Skip the bundle parent: it has list price 0 and exists only to
            // group children. We attack the components instead.
            if (la.isBundleParent) {
                if (la.effectiveDiscount > 0) {
                    recs.add(buildRec(quoteId, la,
                        'Bundle Optimization',
                        0,
                        'QuantumBit Complete Solution is a bundle parent (USD 0 list). Discounts should never '
                            + 'be applied at the bundle level; the value sits on the bundled SKUs (Essential, '
                            + 'API, Database, Flows). Remove the discount on the bundle itself.'));
                }
                continue;
            }

            // Strategy 1: Header Reallocation - trim the flat header discount
            // per line so we recover margin without touching units.
            if (la.effectiveDiscount > 0) {
                Decimal target = la.effectiveDiscount > 1.5 ? 0.75 : 0;
                recs.add(buildRec(quoteId, la,
                    'Header Reallocation',
                    target,
                    'Header discount of ' + headerDiscount.setScale(2)
                        + '% is applied flat across the quote. Trimming this line to '
                        + target.setScale(2) + '% recovers margin while keeping the QuantumBit deal compliant.'));
            }

            // Strategy 2: Multi-Year Commitment - ARR subscriptions tolerate a
            // controlled discount in exchange for a 3-year commitment.
            if (la.category == 'ARR' && la.subCategory != 'Services'
                && la.netTotal >= 5000 && la.effectiveDiscount < 5.0) {
                Decimal rec = Math.min(ARR_RECOMMENDED_DISCOUNT, 5.0);
                recs.add(buildRec(quoteId, la,
                    'Multi-Year Commitment',
                    rec,
                    la.productName + ' qualifies for a multi-year commitment: offer a '
                        + rec.setScale(2) + '% ARR discount in exchange for a 3-year term. '
                        + 'Net ARR over 36 months still exceeds the single-year baseline.'));
            }

            // Strategy 3: Hero Pricing - the core platform anchors (Essential,
            // Complete Solution, Additional Flows) should hold premium pricing.
            if (la.isHero && la.netTotal >= 5000 && la.effectiveDiscount > 0) {
                recs.add(buildRec(quoteId, la,
                    'Hero Pricing',
                    0,
                    la.productName + ' is a hero SaaS SKU and the value anchor of the QuantumBit deal. '
                        + 'Remove the discount; price uplift of 1.5% list is recommended on the next renewal.'));
            }

            // Strategy 4: Platform Floor - QuantumBit Essential / Database /
            // Complete Solution components cannot be discounted: they support
            // the platform commit and the long-term ARR.
            if (la.subCategory == 'Platform' && !la.isBundleParent
                && la.effectiveDiscount > 0 && la.listPrice > 500) {
                recs.add(buildRec(quoteId, la,
                    'Platform Floor',
                    0,
                    la.productName + ' is a Platform SKU. Platform pricing is the floor for the '
                        + 'QuantumBit ARR commit: discounts cannot be applied without breaching '
                        + 'the platform-pricing policy. Reduce discount to 0%.'));
            }

            // Strategy 5: API Volume Tier - reward API products with controlled
            // volume bonus when units exceed the API tier threshold.
            if (la.subCategory == 'API' && la.quantity != null
                && la.quantity >= API_VOLUME_THRESHOLD
                && la.effectiveDiscount > 1.0) {
                recs.add(buildRec(quoteId, la,
                    'Volume Bonus',
                    1.0,
                    'API volume tier: ' + la.quantity.setScale(0).intValue()
                        + ' API units qualifies for the 1.0% volume bonus on Additional API SKUs. '
                        + 'This replaces the header discount and keeps the deal inside policy without '
                        + 'manual approval.'));
            }

            // Strategy 6: Services Margin - Professional Services have an
            // effective margin floor at 5% discount. Volume rewards above 200h
            // tolerate a small additional concession.
            if (la.subCategory == 'Services' && la.quantity != null) {
                Decimal target;
                String reason;
                if (la.quantity >= SERVICES_VOLUME_THRESHOLD) {
                    target = ONETIME_RECOMMENDED_DISCOUNT;
                    reason = 'Professional Services volume tier: ' + la.quantity.setScale(0).intValue()
                        + ' hours qualifies for the ' + target.setScale(2)
                        + '% services discount band. Keeps the engagement at standard PS margin.';
                } else {
                    target = Math.max(0, la.effectiveDiscount - 2.0);
                    reason = 'Professional Services margin floor: cap the line discount at '
                        + target.setScale(2) + '% to keep the engagement above the standard PS margin '
                        + 'floor. PS billing rate must remain inside the QuantumBit Services policy.';
                }
                if (la.effectiveDiscount > target) {
                    recs.add(buildRec(quoteId, la,
                        la.quantity >= SERVICES_VOLUME_THRESHOLD ? 'Volume Bonus' : 'Services Margin',
                        target,
                        reason));
                }
            }

            // Strategy 7: Maintenance Anchor - Software Maintenance is the
            // lifetime-value anchor. It must never carry a discount: the
            // recurring maintenance revenue funds the renewal motion.
            if (la.subCategory == 'Maintenance' && la.effectiveDiscount > 0) {
                recs.add(buildRec(quoteId, la,
                    'Maintenance Anchor',
                    0,
                    'Software Maintenance is the lifetime-value anchor on the QuantumBit subscription. '
                        + 'Maintenance lines cannot be discounted: the recurring maintenance revenue '
                        + 'funds the renewal motion. Reduce discount to 0%.'));
            }

            // Strategy 8: Margin Protection - low-ticket subscriptions (≤ USD 1,000
            // list) do not tolerate any discount.
            if (la.listPrice != null && la.listPrice > 0 && la.listPrice <= 1000
                && la.effectiveDiscount > 0 && la.subCategory != 'Bundle') {
                recs.add(buildRec(quoteId, la,
                    'Margin Protection',
                    0,
                    'Low-ticket SaaS line (list USD ' + la.listPrice.setScale(2)
                        + '). Margin floor reached: discount must be removed to keep '
                        + 'unit profitability above the QuantumBit policy.'));
            }

            // Strategy 9: Compliance - line discount above policy threshold.
            Decimal threshold = (la.category == 'ARR') ? ARR_DISCOUNT_THRESHOLD
                : ((la.category == 'MRR') ? MRR_DISCOUNT_THRESHOLD : ONETIME_DISCOUNT_THRESHOLD);
            if (la.effectiveDiscount > threshold) {
                recs.add(buildRec(quoteId, la,
                    'Compliance',
                    threshold,
                    'Effective discount of ' + la.effectiveDiscount.setScale(2)
                        + '% exceeds the QuantumBit ' + la.category + ' compliance threshold ('
                        + threshold.setScale(2) + '%). Bring it back to '
                        + threshold.setScale(2) + '% to avoid an approval cycle.'));
            }
        }

        // De-duplicate per (lineItemId, strategy): keep the one with bigger impact.
        Map<String, DealDesk_Recommendation__c> uniq = new Map<String, DealDesk_Recommendation__c>();
        for (DealDesk_Recommendation__c rec : recs) {
            String key = rec.QuoteLineItemId__c + '|' + rec.Strategy__c;
            DealDesk_Recommendation__c existing = uniq.get(key);
            if (existing == null
                || Math.abs(rec.Net_Increase__c == null ? 0 : rec.Net_Increase__c)
                   > Math.abs(existing.Net_Increase__c == null ? 0 : existing.Net_Increase__c)) {
                uniq.put(key, rec);
            }
        }
        return new List<DealDesk_Recommendation__c>(uniq.values());
    }

    private static DealDesk_Recommendation__c buildRec(
        Id quoteId, LineAnalysis la, String strategy, Decimal recDiscount, String reason
    ) {
        Decimal netIncrease = calculateNetIncrease(la, recDiscount);
        return new DealDesk_Recommendation__c(
            Quote__c = quoteId,
            QuoteLineItemId__c = la.lineItemId,
            Product_Name__c = la.productName,
            Category__c = la.category,
            Sub_Category__c = la.subCategory,
            Strategy__c = strategy,
            Reason__c = reason,
            Current_Discount__c = la.effectiveDiscount.setScale(2),
            Recommended_Discount__c = recDiscount.setScale(2),
            Net_Increase__c = netIncrease.setScale(2),
            Applied__c = false
        );
    }

    private static Decimal calculateNetIncrease(LineAnalysis la, Decimal recommendedDiscount) {
        if (la.listPrice == null || la.listPrice == 0 || la.quantity == null) {
            return 0;
        }
        Decimal currentAmount = la.listPrice * la.quantity * (1 - la.effectiveDiscount / 100);
        Decimal recommendedAmount = la.listPrice * la.quantity * (1 - recommendedDiscount / 100);
        return recommendedAmount - currentAmount;
    }

    // Same priority order used by QbDealDeskApplyRecommendations.
    private static final Map<String, Integer> APPLY_STRATEGY_PRIORITY = new Map<String, Integer>{
        'Multi-Year Commitment' => 1,
        'Volume Bonus' => 2,
        'Services Margin' => 3,
        'Header Reallocation' => 4,
        'Compliance' => 5,
        'Platform Floor' => 6,
        'Maintenance Anchor' => 7,
        'Margin Protection' => 8,
        'Hero Pricing' => 9,
        'Bundle Optimization' => 10
    };

    private static List<DealDesk_Recommendation__c> capRecommendations(
        List<DealDesk_Recommendation__c> recs
    ) {
        Map<Id, DealDesk_Recommendation__c> primaryPerLine = new Map<Id, DealDesk_Recommendation__c>();
        for (DealDesk_Recommendation__c rec : recs) {
            DealDesk_Recommendation__c current = primaryPerLine.get(rec.QuoteLineItemId__c);
            if (current == null || beatsAsPrimary(rec, current)) {
                primaryPerLine.put(rec.QuoteLineItemId__c, rec);
            }
        }

        List<DealDesk_Recommendation__c> secondary = new List<DealDesk_Recommendation__c>();
        for (DealDesk_Recommendation__c rec : recs) {
            if (primaryPerLine.get(rec.QuoteLineItemId__c) != rec) {
                secondary.add(rec);
            }
        }
        sortRecommendationsByImpactDesc(secondary);

        List<DealDesk_Recommendation__c> kept = new List<DealDesk_Recommendation__c>();
        kept.addAll(primaryPerLine.values());
        for (DealDesk_Recommendation__c rec : secondary) {
            if (kept.size() >= MAX_RECOMMENDATIONS) break;
            kept.add(rec);
        }
        if (kept.size() > MAX_RECOMMENDATIONS) {
            sortRecommendationsByImpactDesc(kept);
            List<DealDesk_Recommendation__c> trimmed = new List<DealDesk_Recommendation__c>();
            for (Integer i = 0; i < MAX_RECOMMENDATIONS; i++) {
                trimmed.add(kept[i]);
            }
            kept = trimmed;
        }
        return kept;
    }

    private static Boolean beatsAsPrimary(
        DealDesk_Recommendation__c challenger,
        DealDesk_Recommendation__c current
    ) {
        Integer challengerRank = APPLY_STRATEGY_PRIORITY.containsKey(challenger.Strategy__c)
            ? APPLY_STRATEGY_PRIORITY.get(challenger.Strategy__c) : 99;
        Integer currentRank = APPLY_STRATEGY_PRIORITY.containsKey(current.Strategy__c)
            ? APPLY_STRATEGY_PRIORITY.get(current.Strategy__c) : 99;
        if (challengerRank != currentRank) {
            return challengerRank < currentRank;
        }
        Decimal a = challenger.Net_Increase__c == null ? 0 : Math.abs(challenger.Net_Increase__c);
        Decimal b = current.Net_Increase__c == null ? 0 : Math.abs(current.Net_Increase__c);
        return a > b;
    }

    private static void sortRecommendationsByImpactDesc(List<DealDesk_Recommendation__c> recs) {
        for (Integer i = 0; i < recs.size() - 1; i++) {
            for (Integer j = 0; j < recs.size() - 1 - i; j++) {
                Decimal a = recs[j].Net_Increase__c == null ? 0 : Math.abs(recs[j].Net_Increase__c);
                Decimal b = recs[j + 1].Net_Increase__c == null ? 0 : Math.abs(recs[j + 1].Net_Increase__c);
                if (a < b) {
                    DealDesk_Recommendation__c tmp = recs[j];
                    recs[j] = recs[j + 1];
                    recs[j + 1] = tmp;
                }
            }
        }
    }

    // === Narrative builders =================================================
    private static Map<String, List<LineAnalysis>> groupByCategory(List<LineAnalysis> lines) {
        Map<String, List<LineAnalysis>> grouped = new Map<String, List<LineAnalysis>>{
            'ARR' => new List<LineAnalysis>(),
            'MRR' => new List<LineAnalysis>(),
            'OneTime' => new List<LineAnalysis>()
        };
        for (LineAnalysis la : lines) {
            if (grouped.containsKey(la.category)) {
                grouped.get(la.category).add(la);
            } else {
                grouped.get('ARR').add(la);
            }
        }
        return grouped;
    }

    private static Map<String, List<LineAnalysis>> groupBySubCategory(List<LineAnalysis> lines) {
        Map<String, List<LineAnalysis>> grouped = new Map<String, List<LineAnalysis>>();
        for (LineAnalysis la : lines) {
            if (!grouped.containsKey(la.subCategory)) {
                grouped.put(la.subCategory, new List<LineAnalysis>());
            }
            grouped.get(la.subCategory).add(la);
        }
        return grouped;
    }

    private static String buildCategoryNarrative(
        String cat, List<LineAnalysis> catLines,
        Map<String, List<LineAnalysis>> bySub,
        Decimal headerDiscount,
        List<DealDesk_Recommendation__c> recs
    ) {
        if (catLines == null || catLines.isEmpty()) {
            return 'No ' + cat + ' line items in this QuantumBit quote.';
        }

        Decimal totalAmount = 0;
        Decimal totalEffectiveDiscount = 0;
        Decimal totalUnits = 0;
        for (LineAnalysis la : catLines) {
            totalAmount += la.netTotal;
            totalEffectiveDiscount += la.effectiveDiscount;
            totalUnits += (la.quantity != null ? la.quantity : 0);
        }
        Decimal avgDiscount = (totalEffectiveDiscount / catLines.size()).setScale(2);

        String label = (cat == 'ARR')
            ? 'Total ARR (QuantumBit subscriptions, API and platform)'
            : (cat == 'MRR'
                ? 'Total MRR (QuantumBit monthly subscriptions)'
                : 'Total One Time (QuantumBit Professional Services)');

        String s = label + ' is USD ' + totalAmount.setScale(2).format()
            + ' across ' + catLines.size() + ' line(s) and '
            + totalUnits.setScale(0).intValue() + ' units. '
            + 'Average effective discount is ' + avgDiscount + '%'
            + (headerDiscount > 0
                ? ' (includes a header discount of ' + headerDiscount.setScale(2) + '%).'
                : '.');

        s += '\n\nSub-category mix:';
        for (String sub : new List<String>{ 'Bundle', 'Platform', 'API',
                                            'Automation', 'Maintenance',
                                            'Services', 'Other' }) {
            if (!bySub.containsKey(sub)) continue;
            Decimal subTotal = 0;
            Integer subCount = 0;
            for (LineAnalysis la : bySub.get(sub)) {
                if (la.category != cat) continue;
                subTotal += la.netTotal;
                subCount++;
            }
            if (subCount > 0) {
                s += '\n  - ' + sub + ': ' + subCount
                    + ' line(s), USD ' + subTotal.setScale(2).format();
            }
        }

        Integer catRecCount = 0;
        for (DealDesk_Recommendation__c rec : recs) {
            if (rec.Category__c == cat) {
                catRecCount++;
            }
        }
        if (catRecCount > 0) {
            s += '\n\nThere are ' + catRecCount + ' ' + cat
                + ' recommendation(s) on the Deal Desk Recommendations related list.';
        }
        return s;
    }

    private static String buildChatSummary(
        List<LineAnalysis> lines,
        Map<String, List<LineAnalysis>> byCategory,
        Map<String, List<LineAnalysis>> bySub,
        List<DealDesk_Recommendation__c> recs, Decimal totalIncrease,
        Decimal currentTotal, Decimal newTotal,
        Decimal currentAttainment, Decimal newAttainment,
        Decimal currentCommission, Decimal newCommission, Decimal headerDiscount
    ) {
        String s = 'Here\'s the analysis of your QuantumBit quote. Would you like me to apply the recommended discounts?\n\n';
        s += '**Summary of Revenue Metrics and Recommendations**\n\n';

        for (String cat : new List<String>{ 'ARR', 'MRR', 'OneTime' }) {
            List<LineAnalysis> catLines = byCategory.get(cat);
            if (catLines == null || catLines.isEmpty()) continue;
            Decimal catTotal = 0;
            Decimal catUnits = 0;
            for (LineAnalysis la : catLines) {
                catTotal += la.netTotal;
                catUnits += (la.quantity != null ? la.quantity : 0);
            }
            String header = (cat == 'ARR')
                ? '**ARR Revenue (QuantumBit subscriptions)**'
                : (cat == 'MRR'
                    ? '**MRR Revenue (QuantumBit monthly subscriptions)**'
                    : '**One Time Revenue (QuantumBit Professional Services)**');
            s += header + '\n';
            s += '- Total ' + cat + ': USD ' + catTotal.setScale(2).format()
                + ' across ' + catLines.size() + ' line(s) and '
                + catUnits.setScale(0).intValue() + ' units.\n';
            if (headerDiscount > 0) {
                s += '- Header discount applied flat: ' + headerDiscount.setScale(2) + '%.\n';
            }
            s += '- Sub-category breakdown:\n';
            for (String sub : new List<String>{ 'Bundle', 'Platform', 'API',
                                                'Automation', 'Maintenance',
                                                'Services', 'Other' }) {
                if (!bySub.containsKey(sub)) continue;
                Decimal subTotal = 0;
                Integer subCount = 0;
                for (LineAnalysis la : bySub.get(sub)) {
                    if (la.category != cat) continue;
                    subTotal += la.netTotal;
                    subCount++;
                }
                if (subCount > 0) {
                    s += '   - ' + sub + ': ' + subCount + ' line(s), USD '
                        + subTotal.setScale(2).format() + '\n';
                }
            }
            s += '\n';
        }

        if (!recs.isEmpty()) {
            Map<String, List<DealDesk_Recommendation__c>> byStrategy =
                new Map<String, List<DealDesk_Recommendation__c>>();
            for (DealDesk_Recommendation__c rec : recs) {
                if (!byStrategy.containsKey(rec.Strategy__c)) {
                    byStrategy.put(rec.Strategy__c, new List<DealDesk_Recommendation__c>());
                }
                byStrategy.get(rec.Strategy__c).add(rec);
            }
            for (String strat : new List<String>{ 'Multi-Year Commitment', 'Header Reallocation',
                                                  'Volume Bonus', 'Services Margin',
                                                  'Platform Floor', 'Hero Pricing',
                                                  'Maintenance Anchor', 'Margin Protection',
                                                  'Bundle Optimization', 'Compliance' }) {
                if (!byStrategy.containsKey(strat)) continue;
                s += 'Recommendations - ' + strat + '\n';
                Decimal stratIncrease = 0;
                for (DealDesk_Recommendation__c rec : byStrategy.get(strat)) {
                    Decimal inc = rec.Net_Increase__c == null ? 0 : rec.Net_Increase__c;
                    stratIncrease += inc;
                    s += '- ' + rec.Product_Name__c + ' ('
                        + rec.QuoteLineItemId__c + '): current '
                        + (rec.Current_Discount__c == null ? '0' : rec.Current_Discount__c.setScale(2).format())
                        + '% -> recommended '
                        + (rec.Recommended_Discount__c == null ? '0' : rec.Recommended_Discount__c.setScale(2).format())
                        + '%, Net Increase: USD ' + inc.setScale(2).format() + '.\n';
                }
                s += '- Net Amount Increase if Followed: USD '
                    + stratIncrease.setScale(2).format() + '.\n\n';
            }
        }

        s += 'Commission Impact\n';
        s += '- Current Commission Calculation: The current quote total amount is USD '
            + currentTotal.setScale(2).format()
            + '. With current attainment at ' + currentAttainment.setScale(1) + '% toward SaaS quota, '
            + 'payout remains at ' + COMMISSION_PAYOUT_RATE + '%. The current commission on this quote equals USD '
            + currentCommission.format() + '.\n';
        s += '- Revised Commission Calculation (with Recommendations): The new quote total amount after recommendations is USD '
            + newTotal.setScale(2).format()
            + '. New attainment would be ' + newAttainment + '%, so payout remains at '
            + COMMISSION_PAYOUT_RATE + '%. The revised commission on this quote equals USD '
            + newCommission.format() + '.\n\n';

        s += 'I\'ve created ' + recs.size()
            + ' recommendation(s) on the **Deal Desk** tab -> **Deal Desk Recommendations** related list. '
            + 'Each one shows Strategy, Reason, Current vs Recommended discount, USD Net Increase, and an Applied flag.\n\n';
        s += 'If you\'d like, I can apply these recommended discounts to the quote now. Would you like me to apply them?';
        return s;
    }

    // === Inner type =========================================================
    private class LineAnalysis {
        public Id lineItemId;
        public String productName;
        public String productCode;
        public String category;        // ARR / MRR / OneTime
        public String subCategory;     // Bundle / Platform / API / ...
        public String sellingModelType;
        public Boolean isHero = false;
        public Boolean isBundleParent = false;
        public Decimal lineDiscount;
        public Decimal effectiveDiscount;
        public Decimal netTotal;
        public Decimal quantity;
        public Decimal listPrice;
        public Decimal unitPrice;
    }
}
