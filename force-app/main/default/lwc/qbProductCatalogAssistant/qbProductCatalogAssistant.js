import { LightningElement, api } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import createQuoteForProduct from '@salesforce/apex/QbCatalogAssistantController.createQuoteForProduct';

const SEARCHED_PRODUCT = {
    name: 'QB-PowerCore 1600S',
    sku: 'QB-PWRCORE-1600S',
    stock: 0,
    restockDate: '06/02/2026',
    category: 'Hardware'
};

const SIMILAR_PRODUCTS = [
    {
        key: 'alt1',
        rank: 1,
        name: 'QB-PowerCore 800S',
        sku: 'QB-PWRCORE-800S',
        price: 489,
        stock: 1240,
        similarity: 94,
        reason: 'Same PowerCore series, single PSU form factor, balanced 800W output ideal for mid-tier servers'
    },
    {
        key: 'alt2',
        rank: 2,
        name: 'QB-PowerCore 500S',
        sku: 'QB-PWRCORE-500S',
        price: 299,
        stock: 3680,
        similarity: 87,
        reason: 'Same PowerCore series, entry-level 500W PSU with high availability and cost efficiency'
    },
    {
        key: 'alt3',
        rank: 3,
        name: 'QB-PowerSafe 2000D UPS',
        sku: 'QB-PWRSAFE-2000D',
        price: 1290,
        stock: 320,
        similarity: 78,
        reason: 'Power protection family, redundant 2000W UPS for performance-intensive racks needing uptime'
    }
];

const STOCK_MAX = 5000;
const STOCK_HIGH = 1500;
const STOCK_MED = 500;
const SEARCH_DELAY_MS = 1800;

export default class QbProductCatalogAssistant extends NavigationMixin(LightningElement) {
    @api recordId;

    searchTerm = '';
    state = 'idle';
    selectedProduct = null;
    quantityValue = 100;

    get isIdle() { return this.state === 'idle'; }
    get isSearching() { return this.state === 'searching'; }
    get hasResults() {
        return ['results', 'quantity', 'confirm', 'creating'].includes(this.state);
    }
    get isQuantityStep() { return this.state === 'quantity'; }
    get isConfirmStep() { return this.state === 'confirm'; }
    get isCreating() { return this.state === 'creating'; }
    get showCards() { return this.state === 'results'; }

    get searchDisabled() {
        return !this.searchTerm.trim() || this.isSearching || this.state !== 'idle';
    }

    get searched() { return SEARCHED_PRODUCT; }

    get selectedName() {
        return this.selectedProduct ? this.selectedProduct.name : '';
    }

    get selectedPriceFormatted() {
        return this.selectedProduct
            ? '$' + this.selectedProduct.price.toLocaleString('en-US') + '/unit'
            : '';
    }

    get quantityTotalFormatted() {
        if (!this.selectedProduct) return '';
        const total = this.selectedProduct.price * this.quantityValue;
        return new Intl.NumberFormat('en-US', {
            style: 'currency', currency: 'USD', maximumFractionDigits: 0
        }).format(total);
    }

    get quantityFormatted() {
        return new Intl.NumberFormat('en-US').format(this.quantityValue);
    }

    get confirmSummary() {
        if (!this.selectedProduct) return '';
        return `${this.selectedProduct.name} — ${this.quantityFormatted} units × ${this.selectedPriceFormatted} = ${this.quantityTotalFormatted}`;
    }

    get alternatives() {
        return SIMILAR_PRODUCTS.map(p => ({
            ...p,
            rankClass: 'alt-rank alt-rank-' + p.rank,
            priceFormatted: '$' + p.price.toLocaleString('en-US') + '/unit',
            stockFormatted: new Intl.NumberFormat('en-US').format(p.stock),
            barStyle: `width: ${Math.min(Math.round((p.stock / STOCK_MAX) * 100), 100)}%`,
            barClass: 'alt-bar-fill alt-bar-fill--' + (p.stock >= STOCK_HIGH ? 'high' : p.stock >= STOCK_MED ? 'med' : 'low'),
            dotClass: 'alt-dot alt-dot--' + (p.stock >= STOCK_HIGH ? 'high' : p.stock >= STOCK_MED ? 'med' : 'low'),
            similarityStyle: `color: ${p.similarity >= 90 ? '#16a34a' : p.similarity >= 85 ? '#d97706' : '#3b82f6'}`
        }));
    }

    handleSearchInput(event) {
        this.searchTerm = event.target.value;
    }

    handleSearchKeyup(event) {
        if (event.key === 'Enter' && !this.searchDisabled) {
            this.handleSearch();
        }
    }

    handleSearch() {
        if (this.searchDisabled) return;
        this.state = 'searching';
        // eslint-disable-next-line @lwc/lwc/no-async-operation
        setTimeout(() => { this.state = 'results'; }, SEARCH_DELAY_MS);
    }

    handleSelectProduct(event) {
        const key = event.currentTarget.dataset.key;
        this.selectedProduct = SIMILAR_PRODUCTS.find(p => p.key === key);
        this.quantityValue = 100;
        this.state = 'quantity';
    }

    handleQuantityChange(event) {
        const val = parseInt(event.target.value, 10);
        this.quantityValue = isNaN(val) || val < 1 ? 1 : val;
    }

    handleQuantityConfirm() {
        this.state = 'confirm';
    }

    handleQuantityBack() {
        this.selectedProduct = null;
        this.state = 'results';
    }

    handleAddAnother() {
        this.selectedProduct = null;
        this.state = 'results';
    }

    async handleConfirmCreate() {
        this.state = 'creating';
        try {
            const quoteId = await createQuoteForProduct({
                accountId: this.recordId,
                productName: this.selectedProduct.name,
                quantity: this.quantityValue
            });

            this.dispatchEvent(new ShowToastEvent({
                title: 'Quote created',
                message: this.confirmSummary,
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
                message: error.body?.message || 'Quote could not be created.',
                variant: 'error'
            }));
            this.state = 'confirm';
        }
    }

    handleReset() {
        this.state = 'idle';
        this.searchTerm = '';
        this.selectedProduct = null;
        this.quantityValue = 100;
    }
}
