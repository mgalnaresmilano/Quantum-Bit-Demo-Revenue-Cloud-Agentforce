List<Product2> prods = [
    SELECT Id, Name, ProductCode
    FROM Product2
    WHERE ProductCode IN ('QB-PWRCORE-1600S','QB-PWRCORE-800S','QB-PWRCORE-500S')
];

Map<String, Decimal> stockByCode = new Map<String, Decimal>{
    'QB-PWRCORE-1600S' => 0,
    'QB-PWRCORE-800S'  => 1240,
    'QB-PWRCORE-500S'  => 3680
};

for (Product2 p : prods) {
    p.put('Stock__c', stockByCode.get(p.ProductCode));
}
update prods;

System.debug('Updated ' + prods.size() + ' QB-PowerCore products with Stock__c.');
for (Product2 p : prods) {
    System.debug(p.Name + ' (' + p.ProductCode + ') -> Stock__c = ' + p.get('Stock__c'));
}
