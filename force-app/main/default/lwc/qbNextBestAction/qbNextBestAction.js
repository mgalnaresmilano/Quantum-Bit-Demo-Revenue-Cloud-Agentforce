import { LightningElement, api } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import createOpportunityForNBA from '@salesforce/apex/QbNextBestActionController.createOpportunityForNBA';
import placeQuoteForNBA from '@salesforce/apex/QbNextBestActionController.placeQuoteForNBA';

const STOCK_HIGH = 200;
const STOCK_MED = 80;
const STOCK_MAX_FOR_BAR = 1000;

const RECOMMENDATIONS = [
    {
        key: 'datacenter_compute',
        rank: 1,
        title: 'Datacenter Compute Refresh + 4 productos',
        reason: 'Telefónica Tech anunció Datacenter Refresh Q3. Cross-sell de Intel Xeon Platinum 8360Y, 128GB LRDIMM, Q-Drive NVX 8TB y QB-NetLink 100G Ultra — 78% conv. en deals Tier-3 y 81% adjunción Xeon→LRDIMM.',
        confidence: 94,
        revenue: '182K€',
        productCount: 4,
        products: [
            { name: 'Intel Xeon Platinum 8360Y', stock: 142 },
            { name: '128GB LRDIMM', stock: 386 },
            { name: 'Q-Drive NVX 8TB', stock: 220 },
            { name: 'QB-NetLink 100G Ultra', stock: 86 }
        ]
    },
    {
        key: 'enterprise_genai',
        rank: 2,
        title: 'GenAI Platform Stack + 4 licencias',
        reason: 'Iniciativa GenAI confirmada en Q1 con presupuesto IT modernization. Cross-sell de QuantumBit Database, Gen AI License, API Management Solution y vSphere Enterprise — bundle Enterprise +45% YoY.',
        confidence: 87,
        revenue: '150K€',
        productCount: 4,
        products: [
            { name: 'QuantumBit Database', stock: 480 },
            { name: 'QuantumBit Gen AI License', stock: 64 },
            { name: 'QB API Management Solution', stock: 180 },
            { name: 'vSphere Enterprise', stock: 320 }
        ]
    },
    {
        key: 'resilience_power',
        rank: 3,
        title: 'Resilience & Power Stack + 4 productos',
        reason: 'Auditoría ISO 27001 prevista en Q2 + SLA uptime 99.99%. Cross-sell de QB-PowerSafe 2000D UPS, QuantumShell 10U Rack, QB-PowerCore 800S y QB-RAIDForce 500 — 52% conv. en infra Tier-3.',
        confidence: 82,
        revenue: '88K€',
        productCount: 4,
        products: [
            { name: 'QB-PowerSafe 2000D UPS', stock: 320 },
            { name: 'QuantumShell 10U Rack', stock: 96 },
            { name: 'QB-PowerCore 800S', stock: 1240 },
            { name: 'QB-RAIDForce 500', stock: 156 }
        ]
    }
];

export default class QbNextBestAction extends NavigationMixin(LightningElement) {
    @api recordId;

    loadingKey = null;

    get isProcessing() {
        return this.loadingKey !== null;
    }

    get recommendations() {
        return RECOMMENDATIONS.map(r => ({
            ...r,
            rankClass: 'qb-nba-rank qb-nba-rank-' + r.rank,
            confidenceStyle: `color: ${r.confidence >= 90 ? '#16a34a' : r.confidence >= 85 ? '#d97706' : '#3b82f6'}`,
            isLoading: this.loadingKey === r.key,
            stockExpanded: this._expandedKeys.has(r.key),
            stockChevronIcon: this._expandedKeys.has(r.key) ? 'utility:chevronup' : 'utility:chevrondown',
            enrichedProducts: r.products.map((p, idx) => ({
                ...p,
                id: r.key + '-' + idx,
                stockFormatted: new Intl.NumberFormat('es-ES').format(p.stock),
                stockLevel: p.stock >= STOCK_HIGH ? 'high' : p.stock >= STOCK_MED ? 'med' : 'low',
                stockClass: 'qb-stock-dot qb-stock-dot--' + (p.stock >= STOCK_HIGH ? 'high' : p.stock >= STOCK_MED ? 'med' : 'low'),
                barStyle: `width: ${Math.min(Math.round((p.stock / STOCK_MAX_FOR_BAR) * 100), 100)}%`,
                barClass: 'qb-stock-bar-fill qb-stock-bar-fill--' + (p.stock >= STOCK_HIGH ? 'high' : p.stock >= STOCK_MED ? 'med' : 'low')
            })),
            totalStock: new Intl.NumberFormat('es-ES').format(
                r.products.reduce((sum, p) => sum + p.stock, 0)
            ),
            allInStock: r.products.every(p => p.stock >= STOCK_MED)
        }));
    }

    _expandedKeys = new Set();

    handleToggleStock(event) {
        const key = event.currentTarget.dataset.key;
        if (this._expandedKeys.has(key)) {
            this._expandedKeys.delete(key);
        } else {
            this._expandedKeys.add(key);
        }
        this._expandedKeys = new Set(this._expandedKeys);
    }

    async handleCreateQuote(event) {
        const key = event.currentTarget.dataset.key;
        this.loadingKey = key;

        try {
            const oppId = await createOpportunityForNBA({
                accountId: this.recordId,
                nbaKey: key
            });

            const quoteId = await placeQuoteForNBA({
                opportunityId: oppId,
                accountId: this.recordId,
                nbaKey: key
            });

            const rec = RECOMMENDATIONS.find(r => r.key === key);
            this.dispatchEvent(new ShowToastEvent({
                title: 'Presupuesto creado',
                message: `"${rec.title}" — Quote generado con ${rec.productCount} productos.`,
                variant: 'success'
            }));

            this[NavigationMixin.Navigate]({
                type: 'standard__recordPage',
                attributes: {
                    recordId: quoteId,
                    objectApiName: 'Quote',
                    actionName: 'view'
                }
            });
        } catch (error) {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Error',
                message: error.body?.message || 'No se pudo crear el presupuesto.',
                variant: 'error'
            }));
        } finally {
            this.loadingKey = null;
        }
    }
}
