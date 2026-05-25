// Existencias solo en productos físicos/tangibles.
// Servicios, licencias, software, mantenimiento y suscripciones → null.
List<QuoteLineItem> lines = [
    SELECT Id, Product2.Name, Product2.Family, Product2.Type, Existencias__c
    FROM QuoteLineItem
];

// Palabras clave que indican producto intangible → sin existencias
List<String> intangibleKeywords = new List<String>{
    'service', 'services', 'servicio', 'servicios',
    'license', 'licencia', 'licence',
    'software', 'subscription', 'suscripcion',
    'maintenance', 'mantenimiento',
    'support', 'soporte',
    'consulting', 'consultoría', 'consultoria',
    'training', 'formacion', 'formación',
    'implementation', 'implementacion',
    'onboarding', 'setup', 'configuration',
    'api', 'saas', 'paas', 'iaas',
    'cloud', 'platform', 'plataforma',
    'flow', 'flows', 'automation', 'automatizacion',
    'essential', 'bundle', 'complete',
    'database', 'additional', 'add-on', 'addon'
};

for (QuoteLineItem li : lines) {
    String nombre = li.Product2 != null ? li.Product2.Name.toLowerCase() : '';
    String familia = li.Product2 != null && li.Product2.Family != null
        ? li.Product2.Family.toLowerCase() : '';

    Boolean esIntangible = false;

    // Comprobar por familia del producto si está disponible
    if (familia.contains('service') || familia.contains('license') ||
        familia.contains('software') || familia.contains('subscription')) {
        esIntangible = true;
    }

    // Comprobar por nombre del producto
    if (!esIntangible) {
        for (String keyword : intangibleKeywords) {
            if (nombre.contains(keyword)) {
                esIntangible = true;
                break;
            }
        }
    }

    if (esIntangible) {
        li.Existencias__c = null; // Productos intangibles: sin stock
    } else {
        // Producto físico/tangible: asignar stock realista
        if (nombre.contains('jacket') || nombre.contains('chaqueta') ||
            nombre.contains('parka') || nombre.contains('anorak')) {
            li.Existencias__c = 240;
        } else if (nombre.contains('trouser') || nombre.contains('pantalon') ||
                   nombre.contains('pant')) {
            li.Existencias__c = 310;
        } else if (nombre.contains('vest') || nombre.contains('chaleco')) {
            li.Existencias__c = 185;
        } else if (nombre.contains('shirt') || nombre.contains('camiseta') ||
                   nombre.contains('polo')) {
            li.Existencias__c = 420;
        } else if (nombre.contains('boot') || nombre.contains('bota') ||
                   nombre.contains('shoe') || nombre.contains('zapato')) {
            li.Existencias__c = 150;
        } else if (nombre.contains('helmet') || nombre.contains('casco') ||
                   nombre.contains('glove') || nombre.contains('guante')) {
            li.Existencias__c = 380;
        } else {
            li.Existencias__c = 200; // físico genérico
        }
    }
}

update lines;

Integer conStock = 0;
Integer sinStock = 0;
for (QuoteLineItem li : lines) {
    if (li.Existencias__c != null) conStock++;
    else sinStock++;
}
System.debug('Con existencias: ' + conStock + ' | Sin existencias (intangibles): ' + sinStock);
