// ═════════════════════════════════════════════════════════════════════════════
// Cambia toda la oportunidad "QuantumBit Complete Solution" + Acme a USD.
// 1. Borrar Quotes asociadas a la Opp (vacías o no — perdidas para empezar limpio)
// 2. Borrar OpportunityLineItems
// 3. Cambiar CurrencyIsoCode de Opp a USD
// 4. Account Acme + Contacts → USD
// 5. Recrear OpportunityLineItems con PBE USD del Standard Pricebook
// ═════════════════════════════════════════════════════════════════════════════

Id oppId     = '006g8000002mqnxAAA';
Id accountId = '001g800000C25pwAAB';

// ─── 1. Borrar todas las Quotes (con sus QLIs) de esta Opp ───
List<Quote> quotes = [SELECT Id, Name FROM Quote WHERE OpportunityId = :oppId];
if (!quotes.isEmpty()) {
    delete [SELECT Id FROM QuoteLineItem WHERE QuoteId IN :quotes];
    delete quotes;
    System.debug('🗑️  ' + quotes.size() + ' Quotes (y sus QLIs) borradas');
}

// ─── 2. Borrar OpportunityLineItems ───
List<OpportunityLineItem> olis = [SELECT Id FROM OpportunityLineItem WHERE OpportunityId = :oppId];
if (!olis.isEmpty()) {
    delete olis;
    System.debug('🗑️  ' + olis.size() + ' OpportunityLineItems borrados');
}

// ─── 3. Cambiar Opp a USD ───
Opportunity opp = [SELECT Id, Name, CurrencyIsoCode, Pricebook2Id FROM Opportunity WHERE Id = :oppId];
opp.CurrencyIsoCode = 'USD';
update opp;
System.debug('✅ Opportunity "' + opp.Name + '" → USD');

// ─── 4. Account Acme + Contacts → USD ───
Account acc = [SELECT Id, CurrencyIsoCode FROM Account WHERE Id = :accountId];
if (acc.CurrencyIsoCode != 'USD') {
    acc.CurrencyIsoCode = 'USD';
    update acc;
    System.debug('✅ Account Acme → USD');
}

List<Contact> cs = [SELECT Id, CurrencyIsoCode FROM Contact WHERE AccountId = :accountId AND CurrencyIsoCode != 'USD'];
for (Contact c : cs) c.CurrencyIsoCode = 'USD';
if (!cs.isEmpty()) {
    update cs;
    System.debug('✅ ' + cs.size() + ' Contacts → USD');
}

// ─── 5. Recrear OpportunityLineItems en USD ───
Id stdPB = [SELECT Id FROM Pricebook2 WHERE IsStandard = true LIMIT 1].Id;
opp = [SELECT Id, Pricebook2Id FROM Opportunity WHERE Id = :oppId];
if (opp.Pricebook2Id == null) {
    opp.Pricebook2Id = stdPB;
    update opp;
}

Map<String, Integer> qtyByCode = new Map<String, Integer>{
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

// Asegura que el PBE USD de QB-COMPLETE no esté a 0
List<PricebookEntry> qbCompleteUSD = [
    SELECT Id, UnitPrice FROM PricebookEntry
    WHERE Product2.ProductCode = 'QB-COMPLETE'
      AND Pricebook2Id = :stdPB AND CurrencyIsoCode = 'USD' AND IsActive = true
];
List<PricebookEntry> toFix = new List<PricebookEntry>();
for (PricebookEntry p : qbCompleteUSD) {
    if (p.UnitPrice == null || p.UnitPrice == 0) {
        p.UnitPrice = 18000;
        toFix.add(p);
    }
}
if (!toFix.isEmpty()) {
    update toFix;
    System.debug('💰 ' + toFix.size() + ' PBE USD de QB-COMPLETE → $18.000');
}

Map<Id, PricebookEntry> pbeByProduct = new Map<Id, PricebookEntry>();
for (PricebookEntry pbe : [
    SELECT Id, Product2Id, UnitPrice, Product2.ProductCode
    FROM PricebookEntry
    WHERE Pricebook2Id = :stdPB
      AND IsActive = true
      AND CurrencyIsoCode = 'USD'
      AND Product2.ProductCode IN :qtyByCode.keySet()
    ORDER BY UnitPrice DESC NULLS LAST
]) {
    if (!pbeByProduct.containsKey(pbe.Product2Id)) pbeByProduct.put(pbe.Product2Id, pbe);
}

List<OpportunityLineItem> newOlis = new List<OpportunityLineItem>();
for (PricebookEntry pbe : pbeByProduct.values()) {
    Integer qty = qtyByCode.get(pbe.Product2.ProductCode);
    if (qty == null) continue;
    newOlis.add(new OpportunityLineItem(
        OpportunityId    = oppId,
        Product2Id       = pbe.Product2Id,
        PricebookEntryId = pbe.Id,
        Quantity         = qty,
        UnitPrice        = pbe.UnitPrice,
        Description      = 'Línea generada por QuantumBit AI — Complete Solution Bundle'
    ));
}
if (!newOlis.isEmpty()) {
    insert newOlis;
    System.debug('✅ ' + newOlis.size() + ' OpportunityLineItems creados en USD');
}

// ─── 6. Verificar Amount final ───
Opportunity check = [SELECT Id, Amount, CurrencyIsoCode FROM Opportunity WHERE Id = :oppId];
System.debug('═════════════════════════════════════════════════════════════════');
System.debug('🎯 Opp QuantumBit Complete Solution: $' + check.Amount + ' ' + check.CurrencyIsoCode);
System.debug('   Pídele ahora al agente: "Create me a quote with QuantumBit Complete Solution"');
System.debug('═════════════════════════════════════════════════════════════════');
