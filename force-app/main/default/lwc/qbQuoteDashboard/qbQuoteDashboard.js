import { LightningElement, track } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';

const STATUS_COLORS = {
    'Borrador':             { bg: '#e2e8f0', text: '#475569', bar: '#94a3b8' },
    'En Revisión':          { bg: '#dbeafe', text: '#1e40af', bar: '#60a5fa' },
    'Revisión Legal':       { bg: '#e0e7ff', text: '#3730a3', bar: '#818cf8' },
    'Aprobado':             { bg: '#d1fae5', text: '#065f46', bar: '#34d399' },
    'Presentado al Cliente':{ bg: '#fef3c7', text: '#92400e', bar: '#fbbf24' },
    'En Negociación':       { bg: '#fce7f3', text: '#9d174d', bar: '#f472b6' },
    'Pendiente de Firma':   { bg: '#fff7ed', text: '#9a3412', bar: '#fb923c' },
    'Aceptado':             { bg: '#d1fae5', text: '#065f46', bar: '#10b981' },
    'Cerrado Ganado':       { bg: '#bbf7d0', text: '#14532d', bar: '#22c55e' },
    'Cerrado Perdido':      { bg: '#fee2e2', text: '#991b1b', bar: '#f87171' },
    'Rechazado':            { bg: '#fee2e2', text: '#991b1b', bar: '#ef4444' },
    'Expirado':             { bg: '#f3e8ff', text: '#6b21a8', bar: '#a78bfa' },
    'Pendiente Aprobación': { bg: '#e0f2fe', text: '#0c4a6e', bar: '#38bdf8' },
    'Contraoferta':         { bg: '#fdf2f8', text: '#831843', bar: '#ec4899' }
};
const DEFAULT_SC = { bg: '#f1f5f9', text: '#334155', bar: '#94a3b8' };
const POS_COLORS = ['#3b82f6','#8b5cf6','#ec4899','#f59e0b','#10b981','#6366f1','#14b8a6','#ef4444'];
const DISC_COLORS = ['#10b981','#3b82f6','#f59e0b','#f97316','#ef4444','#8b5cf6'];

// ═══════════════════════════════════════════════════════════════
// QUANTUMBIT — Quote-to-Cash analytics datasets
// Productos: hardware (Intel Xeon, Q-Drive NVX, RDIMM, NetLink, racks)
//            software (QB Database, API Management, Gen AI, vSphere)
//            bundles (PowerSwerve R750, Q-Rack 750, Enterprise/Starter)
//            servicios (Implementation, Premium Success, Training)
// Clientes: B2B enterprise — telcos, banca, energía, retail, integradores
// ═══════════════════════════════════════════════════════════════

const DATA = {
    THIS_MONTH: {
        pipeline: 1280000, closedWon: 485000, totalQ: 38, accepted: 11, winRate: 38.5,
        avgDays: 22, avgDeal: 34000, avgDisc: 9.8, trend: '+12.7%', trendQ: '+9.4%',
        statuses: [
            { status:'En Negociación',        count:7,  totalValue: 312000 },
            { status:'Presentado al Cliente', count:6,  totalValue: 248000 },
            { status:'Pendiente de Firma',    count:4,  totalValue: 178000 },
            { status:'Cerrado Ganado',        count:5,  totalValue: 224000 },
            { status:'Aprobado',              count:3,  totalValue: 124000 },
            { status:'En Revisión',           count:4,  totalValue: 96000 },
            { status:'Borrador',              count:5,  totalValue: 58000 },
            { status:'Aceptado',              count:2,  totalValue: 82000 },
            { status:'Contraoferta',          count:1,  totalValue: 38000 },
            { status:'Rechazado',             count:1,  totalValue: 22000 }
        ],
        months: [
            { monthLabel:'Ene 26', monthKey:'e26', quoteCount:27, totalValue:780000,  wonCount:12 },
            { monthLabel:'Feb 26', monthKey:'f26', quoteCount:31, totalValue:920000,  wonCount:15 },
            { monthLabel:'Mar 26', monthKey:'m26', quoteCount:35, totalValue:1050000, wonCount:18 },
            { monthLabel:'Abr 26', monthKey:'a26', quoteCount:38, totalValue:1180000, wonCount:11 }
        ],
        products: [
            { productName:'QuantumBit Database',           quoteAppearances:14, totalQuantity:62,  totalRevenue:124000, avgDiscount: 8.6 },
            { productName:'Intel Xeon Platinum 8360Y',     quoteAppearances:12, totalQuantity:48,  totalRevenue:96000,  avgDiscount: 6.2 },
            { productName:'Q-Drive NVX 8TB',               quoteAppearances:11, totalQuantity:142, totalRevenue:78000,  avgDiscount: 4.8 },
            { productName:'128GB LRDIMM',                  quoteAppearances:10, totalQuantity:96,  totalRevenue:62000,  avgDiscount: 3.9 },
            { productName:'QB-NetLink 100G Ultra',         quoteAppearances:8,  totalQuantity:42,  totalRevenue:54000,  avgDiscount: 5.4 },
            { productName:'Gold Hardware Maintenance',     quoteAppearances:9,  totalQuantity:22,  totalRevenue:36000,  avgDiscount: 0.0 }
        ],
        packs: [
            { id:'p1', name:'PowerSwerve R750 Rack Server', items:'Servidor 2U + Xeon + 256GB RAM + Q-Drive NVX', sold:9,  revenue:148000, trend:'+24%', trendClass:'trend--positive' },
            { id:'p2', name:'QuantumBit Starter',           items:'QB Database + API Mgmt + 5 Flows + Soporte',   sold:7,  revenue:84000,  trend:'+18%', trendClass:'trend--positive' },
            { id:'p3', name:'Q-Rack 750',                   items:'Rack 42U + PDU + Cable Mgmt + Cooling',         sold:4,  revenue:62000,  trend:'+11%', trendClass:'trend--positive' }
        ],
        upsell: { upsellRev: 142000, crossRev: 88000, upsellRate:'31.4%', crossRate:'21.6%', avgItems:'5.2', repeat:'62%' },
        crossPairs: [
            { id:'cs1', from:'Intel Xeon Platinum', to:'128GB LRDIMM',         frequency:11, convRate:'82%', barWidth:'width:95%' },
            { id:'cs2', from:'Q-Drive NVX 8TB',     to:'QB-RAIDForce 500',     frequency:8,  convRate:'74%', barWidth:'width:71%' },
            { id:'cs3', from:'QuantumBit Database', to:'Compute Time',         frequency:6,  convRate:'68%', barWidth:'width:55%' }
        ],
        ai: { total:62, rate:'56.4%', revenue: 96000 },
        aiRows: [
            { id:'ai1', type:'Next Best Product',    icon:'utility:sparkle',  rate:'63%', revenue: 42000, barWidth:'width:88%' },
            { id:'ai2', type:'Upsell Sugerido',      icon:'utility:trending', rate:'56%', revenue: 31000, barWidth:'width:62%' },
            { id:'ai3', type:'Bundle Recomendado',   icon:'utility:package',  rate:'49%', revenue: 16000, barWidth:'width:33%' },
            { id:'ai4', type:'Descuento Óptimo',     icon:'utility:percent',  rate:'42%', revenue: 7000,  barWidth:'width:14%' }
        ],
        aging: [
            { label:'< 3 días',   count:8,  severity:'fresh' },
            { label:'3-7 días',   count:5,  severity:'fresh' },
            { label:'7-14 días',  count:3,  severity:'normal' },
            { label:'> 14 días',  count:1,  severity:'aging' }
        ],
        agingTotal: 17,
        discBuckets: [
            { label:'Sin dto.',  count:38,  percentage: 32.4 },
            { label:'1-5%',      count:34,  percentage: 28.9 },
            { label:'6-10%',     count:24,  percentage: 20.3 },
            { label:'11-15%',    count:13,  percentage: 11.0 },
            { label:'16-25%',    count:6,   percentage: 5.1 },
            { label:'>25%',      count:3,   percentage: 2.5 }
        ],
        discTypes: [
            { id:'dt1', type:'Volumen (>$250K deal)',       avgDiscount:'12.8%', quotes:8,  impact: -42000 },
            { id:'dt2', type:'Commit Multi-año (3yr)',      avgDiscount:'9.5%',  quotes:6,  impact: -28000 },
            { id:'dt3', type:'New Logo',                    avgDiscount:'14.2%', quotes:4,  impact: -24000 },
            { id:'dt4', type:'End-of-Quarter',              avgDiscount:'7.8%',  quotes:3,  impact: -12000 }
        ],
        reps: [
            { repId:'r1', repName:'María García López',    totalValue:248000, winRate:54.0 },
            { repId:'r2', repName:'Ana Martínez Ruiz',     totalValue:196000, winRate:48.0 },
            { repId:'r3', repName:'Carlos Rodríguez Sanz', totalValue:172000, winRate:42.0 },
            { repId:'r4', repName:'Laura Sánchez Díaz',    totalValue:142000, winRate:44.0 },
            { repId:'r5', repName:'Javier Fernández Gil',  totalValue:118000, winRate:36.0 }
        ],
        quotes: [
            { id:'q1', quoteNumber:'QB-2026-0218', oppName:'Telefónica Tech – Datacenter Refresh',    status:'En Negociación',        totalValue:184000, lineCount:14, ownerName:'María García',     createdDate:'2026-04-12' },
            { id:'q2', quoteNumber:'QB-2026-0217', oppName:'BBVA – Cloud Infra Upgrade',              status:'Pendiente de Firma',    totalValue:128000, lineCount:11, ownerName:'Carlos Rodríguez', createdDate:'2026-04-11' },
            { id:'q3', quoteNumber:'QB-2026-0216', oppName:'Iberdrola – Smart Grid Compute',          status:'Aceptado',              totalValue:212000, lineCount:18, ownerName:'Ana Martínez',     createdDate:'2026-04-10' },
            { id:'q4', quoteNumber:'QB-2026-0215', oppName:'Repsol – Edge Compute Refinerías',        status:'Presentado al Cliente', totalValue:148000, lineCount:12, ownerName:'Javier Fernández', createdDate:'2026-04-09' }
        ]
    },

    THIS_QUARTER: {
        pipeline: 3640000, closedWon: 1450000, totalQ: 108, accepted: 38, winRate: 42.3,
        avgDays: 28, avgDeal: 33700, avgDisc: 11.2, trend: '+23.4%', trendQ: '+18.2%',
        statuses: [
            { status:'Cerrado Ganado',        count:28, totalValue: 1086000 },
            { status:'En Negociación',        count:15, totalValue: 692000 },
            { status:'Aceptado',              count:14, totalValue: 478000 },
            { status:'Presentado al Cliente', count:12, totalValue: 452000 },
            { status:'Pendiente de Firma',    count:9,  totalValue: 312000 },
            { status:'Aprobado',              count:7,  totalValue: 248000 },
            { status:'En Revisión',           count:6,  totalValue: 164000 },
            { status:'Contraoferta',          count:5,  totalValue: 138000 },
            { status:'Pendiente Aprobación', count:4,  totalValue: 102000 },
            { status:'Borrador',              count:4,  totalValue: 52000 },
            { status:'Rechazado',             count:3,  totalValue: 46000 },
            { status:'Cerrado Perdido',       count:1,  totalValue: 24000 }
        ],
        months: [
            { monthLabel:'Oct 25', monthKey:'o25', quoteCount:26, totalValue:480000,  wonCount:11 },
            { monthLabel:'Nov 25', monthKey:'n25', quoteCount:24, totalValue:455000,  wonCount:10 },
            { monthLabel:'Dic 25', monthKey:'d25', quoteCount:29, totalValue:560000,  wonCount:14 },
            { monthLabel:'Ene 26', monthKey:'e26', quoteCount:27, totalValue:520000,  wonCount:12 },
            { monthLabel:'Feb 26', monthKey:'f26', quoteCount:31, totalValue:640000,  wonCount:15 },
            { monthLabel:'Mar 26', monthKey:'m26', quoteCount:35, totalValue:730000,  wonCount:18 },
            { monthLabel:'Abr 26', monthKey:'a26', quoteCount:38, totalValue:810000,  wonCount:11 }
        ],
        products: [
            { productName:'QuantumBit Database',           quoteAppearances:42, totalQuantity:218,  totalRevenue:540000, avgDiscount: 9.2 },
            { productName:'Intel Xeon Platinum 8360Y',     quoteAppearances:38, totalQuantity:182,  totalRevenue:362000, avgDiscount: 6.5 },
            { productName:'Q-Drive NVX 8TB',               quoteAppearances:34, totalQuantity:560,  totalRevenue:298000, avgDiscount: 5.1 },
            { productName:'128GB LRDIMM',                  quoteAppearances:32, totalQuantity:412,  totalRevenue:264000, avgDiscount: 4.2 },
            { productName:'QB-NetLink 100G Ultra',         quoteAppearances:28, totalQuantity:148,  totalRevenue:198000, avgDiscount: 5.8 },
            { productName:'QuantumBit Gen AI License',     quoteAppearances:24, totalQuantity:96,   totalRevenue:172000, avgDiscount: 7.9 },
            { productName:'QB API Management Solution',    quoteAppearances:22, totalQuantity:74,   totalRevenue:148000, avgDiscount: 8.4 },
            { productName:'QB-PowerSafe 2000D UPS',        quoteAppearances:19, totalQuantity:62,   totalRevenue:112000, avgDiscount: 3.8 }
        ],
        packs: [
            { id:'p1', name:'PowerSwerve R750 Rack Server', items:'Servidor 2U + 2× Xeon Platinum + 512GB + 4× Q-Drive NVX', sold:24, revenue:684000, trend:'+34%', trendClass:'trend--positive' },
            { id:'p2', name:'QuantumBit Enterprise',         items:'QB Database + Gen AI + API Mgmt + Premium Support',      sold:14, revenue:392000, trend:'+42%', trendClass:'trend--positive' },
            { id:'p3', name:'QuantumBit Starter',            items:'QB Database + API Mgmt + 5 Flows + Standard Support',    sold:18, revenue:218000, trend:'+19%', trendClass:'trend--positive' },
            { id:'p4', name:'Q-Rack 750',                    items:'Rack 42U + PDU + Cable Mgmt + Cooling + Stabilizer',     sold:11, revenue:168000, trend:'+12%', trendClass:'trend--positive' }
        ],
        upsell: { upsellRev: 458000, crossRev: 296000, upsellRate:'34.2%', crossRate:'23.8%', avgItems:'6.1', repeat:'64%' },
        crossPairs: [
            { id:'cs1', from:'Intel Xeon Platinum', to:'128GB LRDIMM',         frequency:32, convRate:'81%', barWidth:'width:95%' },
            { id:'cs2', from:'Q-Drive NVX 8TB',     to:'QB-RAIDForce 500',     frequency:24, convRate:'74%', barWidth:'width:74%' },
            { id:'cs3', from:'QuantumBit Database', to:'Compute Time',         frequency:21, convRate:'69%', barWidth:'width:62%' },
            { id:'cs4', from:'QB API Management',   to:'Additional API Flex',  frequency:14, convRate:'58%', barWidth:'width:42%' },
            { id:'cs5', from:'QuantumShell Rack',   to:'QB-PowerSafe 2000D',   frequency:9,  convRate:'52%', barWidth:'width:28%' }
        ],
        ai: { total:152, rate:'57.8%', revenue: 312000 },
        aiRows: [
            { id:'ai1', type:'Next Best Product',    icon:'utility:sparkle',  rate:'64%', revenue: 142000, barWidth:'width:90%' },
            { id:'ai2', type:'Upsell Sugerido',      icon:'utility:trending', rate:'57%', revenue: 94000,  barWidth:'width:62%' },
            { id:'ai3', type:'Bundle Recomendado',   icon:'utility:package',  rate:'55%', revenue: 48000,  barWidth:'width:32%' },
            { id:'ai4', type:'Descuento Óptimo',     icon:'utility:percent',  rate:'44%', revenue: 22000,  barWidth:'width:15%' },
            { id:'ai5', type:'Reactivación Cliente', icon:'utility:rotate',   rate:'36%', revenue: 6000,   barWidth:'width:5%' }
        ],
        aging: [
            { label:'< 3 días',   count:12, severity:'fresh' },
            { label:'3-7 días',   count:9,  severity:'fresh' },
            { label:'7-14 días',  count:7,  severity:'normal' },
            { label:'15-21 días', count:5,  severity:'normal' },
            { label:'22-30 días', count:3,  severity:'aging' },
            { label:'> 30 días',  count:2,  severity:'stale' }
        ],
        agingTotal: 38,
        discBuckets: [
            { label:'Sin dto.',  count:142, percentage: 27.4 },
            { label:'1-5%',      count:138, percentage: 26.6 },
            { label:'6-10%',     count:112, percentage: 21.6 },
            { label:'11-15%',    count:74,  percentage: 14.3 },
            { label:'16-25%',    count:38,  percentage: 7.3 },
            { label:'>25%',      count:14,  percentage: 2.7 }
        ],
        discTypes: [
            { id:'dt1', type:'Volumen (>$500K deal)',       avgDiscount:'13.4%', quotes:28, impact: -148000 },
            { id:'dt2', type:'Commit Multi-año (3-5yr)',    avgDiscount:'9.8%',  quotes:22, impact: -94000 },
            { id:'dt3', type:'Strategic Account',           avgDiscount:'15.6%', quotes:16, impact: -112000 },
            { id:'dt4', type:'New Logo',                    avgDiscount:'16.2%', quotes:11, impact: -82000 },
            { id:'dt5', type:'End-of-Quarter',              avgDiscount:'8.4%',  quotes:9,  impact: -34000 },
            { id:'dt6', type:'Bundle / Tier Upgrade',       avgDiscount:'18.5%', quotes:3,  impact: -28000 }
        ],
        reps: [
            { repId:'r1', repName:'María García López',    totalValue:586000, winRate:52.0 },
            { repId:'r2', repName:'Carlos Rodríguez Sanz', totalValue:482000, winRate:47.0 },
            { repId:'r3', repName:'Ana Martínez Ruiz',     totalValue:418000, winRate:49.5 },
            { repId:'r4', repName:'Javier Fernández Gil',  totalValue:342000, winRate:40.0 },
            { repId:'r5', repName:'Laura Sánchez Díaz',    totalValue:298000, winRate:42.5 },
            { repId:'r6', repName:'Pedro Navarro Ruiz',    totalValue:248000, winRate:38.0 }
        ],
        quotes: [
            { id:'q1',  quoteNumber:'QB-2026-0218', oppName:'Telefónica Tech – Datacenter Refresh',     status:'En Negociación',        totalValue:184000, lineCount:14, ownerName:'María García',     createdDate:'2026-04-12' },
            { id:'q2',  quoteNumber:'QB-2026-0217', oppName:'BBVA – Cloud Infra Upgrade',               status:'Pendiente de Firma',    totalValue:128000, lineCount:11, ownerName:'Carlos Rodríguez', createdDate:'2026-04-11' },
            { id:'q3',  quoteNumber:'QB-2026-0216', oppName:'Iberdrola – Smart Grid Compute',           status:'Aceptado',              totalValue:212000, lineCount:18, ownerName:'Ana Martínez',     createdDate:'2026-04-10' },
            { id:'q4',  quoteNumber:'QB-2026-0215', oppName:'Repsol – Edge Compute Refinerías',         status:'Presentado al Cliente', totalValue:148000, lineCount:12, ownerName:'Javier Fernández', createdDate:'2026-04-09' },
            { id:'q5',  quoteNumber:'QB-2026-0214', oppName:'Mapfre – Modernización Core IT',           status:'Aprobado',              totalValue:96000,  lineCount:9,  ownerName:'Laura Sánchez',    createdDate:'2026-04-08' },
            { id:'q6',  quoteNumber:'QB-2026-0213', oppName:'CaixaBank – Datacenter Tier-3',            status:'Cerrado Ganado',        totalValue:324000, lineCount:22, ownerName:'María García',     createdDate:'2026-04-07' },
            { id:'q7',  quoteNumber:'QB-2026-0212', oppName:'Inditex – Plataforma E-commerce GenAI',    status:'En Revisión',           totalValue:412000, lineCount:28, ownerName:'Pedro Navarro',    createdDate:'2026-04-06' },
            { id:'q8',  quoteNumber:'QB-2026-0211', oppName:'Acciona Energía – HPC Wind Forecast',      status:'Contraoferta',          totalValue:158000, lineCount:13, ownerName:'Ana Martínez',     createdDate:'2026-03-22' }
        ]
    },

    THIS_YEAR: {
        pipeline: 6280000, closedWon: 2480000, totalQ: 186, accepted: 62, winRate: 44.1,
        avgDays: 31, avgDeal: 33800, avgDisc: 12.1, trend: '+31.7%', trendQ: '+26.5%',
        statuses: [
            { status:'Cerrado Ganado',        count:62, totalValue: 2480000 },
            { status:'Aceptado',              count:24, totalValue: 868000 },
            { status:'En Negociación',        count:18, totalValue: 942000 },
            { status:'Presentado al Cliente', count:16, totalValue: 652000 },
            { status:'Pendiente de Firma',    count:12, totalValue: 458000 },
            { status:'Aprobado',              count:10, totalValue: 402000 },
            { status:'En Revisión',           count:9,  totalValue: 308000 },
            { status:'Contraoferta',          count:7,  totalValue: 244000 },
            { status:'Pendiente Aprobación', count:6,  totalValue: 188000 },
            { status:'Revisión Legal',        count:4,  totalValue: 142000 },
            { status:'Borrador',              count:7,  totalValue: 96000 },
            { status:'Rechazado',             count:5,  totalValue: 88000 },
            { status:'Cerrado Perdido',       count:3,  totalValue: 58000 },
            { status:'Expirado',              count:3,  totalValue: 42000 }
        ],
        months: [
            { monthLabel:'May 25', monthKey:'m25', quoteCount:18, totalValue:320000,  wonCount:7 },
            { monthLabel:'Jun 25', monthKey:'j25', quoteCount:16, totalValue:285000,  wonCount:6 },
            { monthLabel:'Jul 25', monthKey:'jl',  quoteCount:21, totalValue:368000,  wonCount:9 },
            { monthLabel:'Ago 25', monthKey:'ag',  quoteCount:23, totalValue:412000,  wonCount:8 },
            { monthLabel:'Sep 25', monthKey:'s25', quoteCount:19, totalValue:340000,  wonCount:7 },
            { monthLabel:'Oct 25', monthKey:'o25', quoteCount:26, totalValue:480000,  wonCount:11 },
            { monthLabel:'Nov 25', monthKey:'n25', quoteCount:24, totalValue:455000,  wonCount:10 },
            { monthLabel:'Dic 25', monthKey:'d25', quoteCount:29, totalValue:560000,  wonCount:14 },
            { monthLabel:'Ene 26', monthKey:'e26', quoteCount:27, totalValue:520000,  wonCount:12 },
            { monthLabel:'Feb 26', monthKey:'f26', quoteCount:31, totalValue:640000,  wonCount:15 },
            { monthLabel:'Mar 26', monthKey:'m26', quoteCount:35, totalValue:730000,  wonCount:18 },
            { monthLabel:'Abr 26', monthKey:'a26', quoteCount:38, totalValue:810000,  wonCount:11 }
        ],
        products: [
            { productName:'QuantumBit Database',           quoteAppearances:78, totalQuantity:412,  totalRevenue:1024000, avgDiscount: 9.5 },
            { productName:'Intel Xeon Platinum 8360Y',     quoteAppearances:68, totalQuantity:328,  totalRevenue:642000,  avgDiscount: 6.8 },
            { productName:'Q-Drive NVX 8TB',               quoteAppearances:54, totalQuantity:920,  totalRevenue:486000,  avgDiscount: 5.4 },
            { productName:'128GB LRDIMM',                  quoteAppearances:48, totalQuantity:720,  totalRevenue:458000,  avgDiscount: 4.6 },
            { productName:'QuantumBit Gen AI License',     quoteAppearances:42, totalQuantity:198,  totalRevenue:382000,  avgDiscount: 8.2 },
            { productName:'QB-NetLink 100G Ultra',         quoteAppearances:46, totalQuantity:248,  totalRevenue:348000,  avgDiscount: 6.1 },
            { productName:'QB API Management Solution',    quoteAppearances:38, totalQuantity:134,  totalRevenue:268000,  avgDiscount: 8.8 },
            { productName:'QB-PowerSafe 2000D USP',        quoteAppearances:30, totalQuantity:108,  totalRevenue:198000,  avgDiscount: 4.1 },
            { productName:'QuantumShell 10U Rack',         quoteAppearances:27, totalQuantity:72,   totalRevenue:158000,  avgDiscount: 5.7 },
            { productName:'vSphere Enterprise',            totalRevenue:142000, quoteAppearances:24, totalQuantity:186,  avgDiscount: 7.2 }
        ],
        packs: [
            { id:'p1', name:'PowerSwerve R750 Rack Server', items:'Servidor 2U + 2× Xeon Platinum + 512GB + 4× Q-Drive NVX', sold:48, revenue:1380000, trend:'+32%', trendClass:'trend--positive' },
            { id:'p2', name:'QuantumBit Enterprise',         items:'QB Database + Gen AI + API Mgmt + Premium Support',      sold:26, revenue:728000,  trend:'+45%', trendClass:'trend--positive' },
            { id:'p3', name:'QuantumBit Starter',            items:'QB Database + API Mgmt + 5 Flows + Standard Support',    sold:34, revenue:412000,  trend:'+18%', trendClass:'trend--positive' },
            { id:'p4', name:'Q-Rack 750',                    items:'Rack 42U + PDU + Cable Mgmt + Cooling + Stabilizer',     sold:22, revenue:336000,  trend:'+14%', trendClass:'trend--positive' },
            { id:'p5', name:'QB Business Critical',          items:'HA + Premium Success + 24×7 + Solutions Architect',      sold:14, revenue:284000,  trend:'Nuevo',trendClass:'trend--neutral' }
        ],
        upsell: { upsellRev: 798000, crossRev: 512000, upsellRate:'36.8%', crossRate:'25.4%', avgItems:'6.4', repeat:'66%' },
        crossPairs: [
            { id:'cs1', from:'Intel Xeon Platinum', to:'128GB LRDIMM',         frequency:58, convRate:'78%', barWidth:'width:95%' },
            { id:'cs2', from:'Q-Drive NVX 8TB',     to:'QB-RAIDForce 500',     frequency:44, convRate:'72%', barWidth:'width:76%' },
            { id:'cs3', from:'QuantumBit Database', to:'Compute Time',         frequency:36, convRate:'68%', barWidth:'width:62%' },
            { id:'cs4', from:'QB API Management',   to:'Additional API Flex',  frequency:26, convRate:'57%', barWidth:'width:45%' },
            { id:'cs5', from:'QuantumShell Rack',   to:'QB-PowerSafe 2000D',   frequency:18, convRate:'51%', barWidth:'width:31%' },
            { id:'cs6', from:'QB Gen AI License',   to:'QB DataGraph',         frequency:14, convRate:'44%', barWidth:'width:24%' }
        ],
        ai: { total:268, rate:'58.9%', revenue: 564000 },
        aiRows: [
            { id:'ai1', type:'Next Best Product',    icon:'utility:sparkle',  rate:'65%', revenue: 248000, barWidth:'width:90%' },
            { id:'ai2', type:'Upsell Sugerido',      icon:'utility:trending', rate:'58%', revenue: 168000, barWidth:'width:65%' },
            { id:'ai3', type:'Bundle Recomendado',   icon:'utility:package',  rate:'59%', revenue: 92000,  barWidth:'width:34%' },
            { id:'ai4', type:'Descuento Óptimo',     icon:'utility:percent',  rate:'46%', revenue: 42000,  barWidth:'width:15%' },
            { id:'ai5', type:'Reactivación Cliente', icon:'utility:rotate',   rate:'37%', revenue: 14000,  barWidth:'width:5%' }
        ],
        aging: [
            { label:'< 3 días',   count:15, severity:'fresh' },
            { label:'3-7 días',   count:12, severity:'fresh' },
            { label:'7-14 días',  count:9,  severity:'normal' },
            { label:'15-21 días', count:7,  severity:'normal' },
            { label:'22-30 días', count:4,  severity:'aging' },
            { label:'31-45 días', count:3,  severity:'aging' },
            { label:'> 45 días',  count:2,  severity:'stale' }
        ],
        agingTotal: 52,
        discBuckets: [
            { label:'Sin dto.',  count:248, percentage: 27.2 },
            { label:'1-5%',      count:238, percentage: 26.1 },
            { label:'6-10%',     count:194, percentage: 21.3 },
            { label:'11-15%',    count:128, percentage: 14.0 },
            { label:'16-25%',    count:72,  percentage: 7.9 },
            { label:'>25%',      count:32,  percentage: 3.5 }
        ],
        discTypes: [
            { id:'dt1', type:'Volumen (>$500K deal)',       avgDiscount:'13.2%', quotes:56, impact: -312000 },
            { id:'dt2', type:'Strategic Account',           avgDiscount:'15.0%', quotes:32, impact: -218000 },
            { id:'dt3', type:'Commit Multi-año (3-5yr)',    avgDiscount:'9.6%',  quotes:46, impact: -198000 },
            { id:'dt4', type:'New Logo',                    avgDiscount:'16.2%', quotes:24, impact: -184000 },
            { id:'dt5', type:'End-of-Quarter',              avgDiscount:'8.1%',  quotes:18, impact: -64000 },
            { id:'dt6', type:'Bundle / Tier Upgrade',       avgDiscount:'19.8%', quotes:6,  impact: -52000 }
        ],
        reps: [
            { repId:'r1', repName:'María García López',    totalValue:962000, winRate:51.0 },
            { repId:'r2', repName:'Carlos Rodríguez Sanz', totalValue:822000, winRate:46.0 },
            { repId:'r3', repName:'Ana Martínez Ruiz',     totalValue:712000, winRate:48.5 },
            { repId:'r4', repName:'Javier Fernández Gil',  totalValue:586000, winRate:40.0 },
            { repId:'r5', repName:'Laura Sánchez Díaz',    totalValue:498000, winRate:41.0 },
            { repId:'r6', repName:'Pedro Navarro Ruiz',    totalValue:432000, winRate:37.0 },
            { repId:'r7', repName:'Elena Torres Vega',     totalValue:368000, winRate:36.0 },
            { repId:'r8', repName:'Miguel López Castro',   totalValue:298000, winRate:34.0 }
        ],
        quotes: [
            { id:'q1',  quoteNumber:'QB-2026-0218', oppName:'Telefónica Tech – Datacenter Refresh',     status:'En Negociación',        totalValue:184000, lineCount:14, ownerName:'María García',     createdDate:'2026-04-12' },
            { id:'q2',  quoteNumber:'QB-2026-0217', oppName:'BBVA – Cloud Infra Upgrade',               status:'Pendiente de Firma',    totalValue:128000, lineCount:11, ownerName:'Carlos Rodríguez', createdDate:'2026-04-11' },
            { id:'q3',  quoteNumber:'QB-2026-0216', oppName:'Iberdrola – Smart Grid Compute',           status:'Aceptado',              totalValue:212000, lineCount:18, ownerName:'Ana Martínez',     createdDate:'2026-04-10' },
            { id:'q4',  quoteNumber:'QB-2026-0215', oppName:'Repsol – Edge Compute Refinerías',         status:'Presentado al Cliente', totalValue:148000, lineCount:12, ownerName:'Javier Fernández', createdDate:'2026-04-09' },
            { id:'q5',  quoteNumber:'QB-2026-0214', oppName:'Mapfre – Modernización Core IT',           status:'Aprobado',              totalValue:96000,  lineCount:9,  ownerName:'Laura Sánchez',    createdDate:'2026-04-08' },
            { id:'q6',  quoteNumber:'QB-2026-0213', oppName:'CaixaBank – Datacenter Tier-3',            status:'Cerrado Ganado',        totalValue:324000, lineCount:22, ownerName:'María García',     createdDate:'2026-04-07' },
            { id:'q7',  quoteNumber:'QB-2026-0212', oppName:'Inditex – Plataforma E-commerce GenAI',    status:'En Revisión',           totalValue:412000, lineCount:28, ownerName:'Pedro Navarro',    createdDate:'2026-03-15' },
            { id:'q8',  quoteNumber:'QB-2026-0211', oppName:'Acciona Energía – HPC Wind Forecast',      status:'Contraoferta',          totalValue:158000, lineCount:13, ownerName:'Elena Torres',     createdDate:'2026-03-08' },
            { id:'q9',  quoteNumber:'QB-2026-0210', oppName:'Santander – Hybrid Cloud LATAM',           status:'Cerrado Ganado',        totalValue:276000, lineCount:19, ownerName:'Carlos Rodríguez', createdDate:'2026-02-20' },
            { id:'q10', quoteNumber:'QB-2026-0209', oppName:'Endesa – AI Predictive Maintenance',       status:'Aceptado',              totalValue:198000, lineCount:14, ownerName:'Ana Martínez',     createdDate:'2026-02-14' },
            { id:'q11', quoteNumber:'QB-2026-0208', oppName:'Ferrovial – Edge IoT Construcción',        status:'Rechazado',             totalValue:62000,  lineCount:6,  ownerName:'Javier Fernández', createdDate:'2026-01-28' },
            { id:'q12', quoteNumber:'QB-2026-0207', oppName:'Naturgy – Grid Modernization Phase 2',     status:'Cerrado Ganado',        totalValue:142000, lineCount:11, ownerName:'Laura Sánchez',    createdDate:'2026-01-15' }
        ]
    },

    ALL: {
        pipeline: 7820000, closedWon: 2980000, totalQ: 218, accepted: 73, winRate: 45.6,
        avgDays: 33, avgDeal: 32100, avgDisc: 12.4, trend: '+38.2%', trendQ: '+32.8%',
        statuses: [
            { status:'Cerrado Ganado',        count:73, totalValue: 2980000 },
            { status:'En Negociación',        count:22, totalValue: 1124000 },
            { status:'Aceptado',              count:28, totalValue: 982000 },
            { status:'Presentado al Cliente', count:19, totalValue: 824000 },
            { status:'Pendiente de Firma',    count:14, totalValue: 568000 },
            { status:'Aprobado',              count:12, totalValue: 482000 },
            { status:'En Revisión',           count:11, totalValue: 386000 },
            { status:'Contraoferta',          count:8,  totalValue: 298000 },
            { status:'Pendiente Aprobación', count:7,  totalValue: 218000 },
            { status:'Revisión Legal',        count:5,  totalValue: 178000 },
            { status:'Borrador',              count:9,  totalValue: 124000 },
            { status:'Rechazado',             count:6,  totalValue: 102000 },
            { status:'Cerrado Perdido',       count:3,  totalValue: 68000 },
            { status:'Expirado',              count:1,  totalValue: 24000 }
        ],
        months: [
            { monthLabel:'Abr 25', monthKey:'ab25', quoteCount:14, totalValue:248000,  wonCount:5 },
            { monthLabel:'May 25', monthKey:'m25',  quoteCount:18, totalValue:320000,  wonCount:7 },
            { monthLabel:'Jun 25', monthKey:'j25',  quoteCount:16, totalValue:285000,  wonCount:6 },
            { monthLabel:'Jul 25', monthKey:'jl',   quoteCount:21, totalValue:368000,  wonCount:9 },
            { monthLabel:'Ago 25', monthKey:'ag',   quoteCount:23, totalValue:412000,  wonCount:8 },
            { monthLabel:'Sep 25', monthKey:'s25',  quoteCount:19, totalValue:340000,  wonCount:7 },
            { monthLabel:'Oct 25', monthKey:'o25',  quoteCount:26, totalValue:480000,  wonCount:11 },
            { monthLabel:'Nov 25', monthKey:'n25',  quoteCount:24, totalValue:455000,  wonCount:10 },
            { monthLabel:'Dic 25', monthKey:'d25',  quoteCount:29, totalValue:560000,  wonCount:14 },
            { monthLabel:'Ene 26', monthKey:'e26',  quoteCount:27, totalValue:520000,  wonCount:12 },
            { monthLabel:'Feb 26', monthKey:'f26',  quoteCount:31, totalValue:640000,  wonCount:15 },
            { monthLabel:'Mar 26', monthKey:'m26',  quoteCount:35, totalValue:730000,  wonCount:18 }
        ],
        products: [
            { productName:'QuantumBit Database',           quoteAppearances:89, totalQuantity:486,  totalRevenue:1248000, avgDiscount: 9.6 },
            { productName:'Intel Xeon Platinum 8360Y',     quoteAppearances:76, totalQuantity:386,  totalRevenue:768000,  avgDiscount: 6.9 },
            { productName:'Q-Drive NVX 8TB',               quoteAppearances:64, totalQuantity:1086, totalRevenue:584000,  avgDiscount: 5.5 },
            { productName:'128GB LRDIMM',                  quoteAppearances:58, totalQuantity:868,  totalRevenue:548000,  avgDiscount: 4.7 },
            { productName:'QuantumBit Gen AI License',     quoteAppearances:52, totalQuantity:248,  totalRevenue:478000,  avgDiscount: 8.3 },
            { productName:'QB-NetLink 100G Ultra',         quoteAppearances:54, totalQuantity:296,  totalRevenue:418000,  avgDiscount: 6.2 },
            { productName:'QB API Management Solution',    quoteAppearances:46, totalQuantity:162,  totalRevenue:328000,  avgDiscount: 8.9 },
            { productName:'QB-PowerSafe 2000D UPS',        quoteAppearances:38, totalQuantity:132,  totalRevenue:248000,  avgDiscount: 4.2 },
            { productName:'QuantumShell 10U Rack',         quoteAppearances:34, totalQuantity:92,   totalRevenue:198000,  avgDiscount: 5.8 },
            { productName:'vSphere Enterprise',            quoteAppearances:30, totalQuantity:228,  totalRevenue:178000,  avgDiscount: 7.4 }
        ],
        packs: [
            { id:'p1', name:'PowerSwerve R750 Rack Server', items:'Servidor 2U + 2× Xeon Platinum + 512GB + 4× Q-Drive NVX', sold:62, revenue:1782000, trend:'+34%', trendClass:'trend--positive' },
            { id:'p2', name:'QuantumBit Enterprise',         items:'QB Database + Gen AI + API Mgmt + Premium Support',      sold:34, revenue:952000,  trend:'+45%', trendClass:'trend--positive' },
            { id:'p3', name:'QuantumBit Starter',            items:'QB Database + API Mgmt + 5 Flows + Standard Support',    sold:42, revenue:512000,  trend:'+20%', trendClass:'trend--positive' },
            { id:'p4', name:'Q-Rack 750',                    items:'Rack 42U + PDU + Cable Mgmt + Cooling + Stabilizer',     sold:28, revenue:428000,  trend:'+16%', trendClass:'trend--positive' },
            { id:'p5', name:'QB Business Critical',          items:'HA + Premium Success + 24×7 + Solutions Architect',      sold:18, revenue:368000,  trend:'+22%', trendClass:'trend--positive' }
        ],
        upsell: { upsellRev: 982000, crossRev: 624000, upsellRate:'37.6%', crossRate:'26.1%', avgItems:'6.6', repeat:'67%' },
        crossPairs: [
            { id:'cs1', from:'Intel Xeon Platinum', to:'128GB LRDIMM',         frequency:67, convRate:'78%', barWidth:'width:95%' },
            { id:'cs2', from:'Q-Drive NVX 8TB',     to:'QB-RAIDForce 500',     frequency:52, convRate:'72%', barWidth:'width:78%' },
            { id:'cs3', from:'QuantumBit Database', to:'Compute Time',         frequency:44, convRate:'66%', barWidth:'width:66%' },
            { id:'cs4', from:'QB API Management',   to:'Additional API Flex',  frequency:31, convRate:'58%', barWidth:'width:46%' },
            { id:'cs5', from:'QuantumShell Rack',   to:'QB-PowerSafe 2000D',   frequency:23, convRate:'52%', barWidth:'width:34%' },
            { id:'cs6', from:'QB Gen AI License',   to:'QB DataGraph',         frequency:19, convRate:'46%', barWidth:'width:28%' }
        ],
        ai: { total:312, rate:'59.9%', revenue: 682000 },
        aiRows: [
            { id:'ai1', type:'Next Best Product',    icon:'utility:sparkle',  rate:'66%', revenue: 298000, barWidth:'width:90%' },
            { id:'ai2', type:'Upsell Sugerido',      icon:'utility:trending', rate:'59%', revenue: 198000, barWidth:'width:66%' },
            { id:'ai3', type:'Bundle Recomendado',   icon:'utility:package',  rate:'61%', revenue: 118000, barWidth:'width:38%' },
            { id:'ai4', type:'Descuento Óptimo',     icon:'utility:percent',  rate:'47%', revenue: 52000,  barWidth:'width:16%' },
            { id:'ai5', type:'Reactivación Cliente', icon:'utility:rotate',   rate:'38%', revenue: 16000,  barWidth:'width:5%' }
        ],
        aging: [
            { label:'< 3 días',   count:18, severity:'fresh' },
            { label:'3-7 días',   count:14, severity:'fresh' },
            { label:'7-14 días',  count:11, severity:'normal' },
            { label:'15-21 días', count:8,  severity:'normal' },
            { label:'22-30 días', count:5,  severity:'aging' },
            { label:'31-45 días', count:3,  severity:'aging' },
            { label:'46-60 días', count:2,  severity:'stale' },
            { label:'> 60 días',  count:1,  severity:'stale' }
        ],
        agingTotal: 62,
        discBuckets: [
            { label:'Sin dto.',  count:292, percentage: 27.0 },
            { label:'1-5%',      count:282, percentage: 26.1 },
            { label:'6-10%',     count:232, percentage: 21.5 },
            { label:'11-15%',    count:154, percentage: 14.3 },
            { label:'16-25%',    count:88,  percentage: 8.1 },
            { label:'>25%',      count:34,  percentage: 3.1 }
        ],
        discTypes: [
            { id:'dt1', type:'Volumen (>$500K deal)',       avgDiscount:'13.4%', quotes:67, impact: -382000 },
            { id:'dt2', type:'Strategic Account',           avgDiscount:'15.2%', quotes:54, impact: -286000 },
            { id:'dt3', type:'Commit Multi-año (3-5yr)',    avgDiscount:'9.7%',  quotes:38, impact: -228000 },
            { id:'dt4', type:'New Logo',                    avgDiscount:'16.5%', quotes:29, impact: -218000 },
            { id:'dt5', type:'End-of-Quarter',              avgDiscount:'8.3%',  quotes:22, impact: -82000 },
            { id:'dt6', type:'Bundle / Tier Upgrade',       avgDiscount:'19.8%', quotes:8,  impact: -68000 }
        ],
        reps: [
            { repId:'r1', repName:'María García López',    totalValue:1124000, winRate:50.0 },
            { repId:'r2', repName:'Carlos Rodríguez Sanz', totalValue:936000,  winRate:46.0 },
            { repId:'r3', repName:'Ana Martínez Ruiz',     totalValue:806000,  winRate:47.0 },
            { repId:'r4', repName:'Javier Fernández Gil',  totalValue:672000,  winRate:39.5 },
            { repId:'r5', repName:'Laura Sánchez Díaz',    totalValue:586000,  winRate:40.5 },
            { repId:'r6', repName:'Pedro Navarro Ruiz',    totalValue:512000,  winRate:36.4 },
            { repId:'r7', repName:'Elena Torres Vega',     totalValue:438000,  winRate:35.0 },
            { repId:'r8', repName:'Miguel López Castro',   totalValue:368000,  winRate:33.5 }
        ],
        quotes: [
            { id:'q1',  quoteNumber:'QB-2026-0218', oppName:'Telefónica Tech – Datacenter Refresh',     status:'En Negociación',        totalValue:184000, lineCount:14, ownerName:'María García',     createdDate:'2026-04-12' },
            { id:'q2',  quoteNumber:'QB-2026-0217', oppName:'BBVA – Cloud Infra Upgrade',               status:'Pendiente de Firma',    totalValue:128000, lineCount:11, ownerName:'Carlos Rodríguez', createdDate:'2026-04-11' },
            { id:'q3',  quoteNumber:'QB-2026-0216', oppName:'Iberdrola – Smart Grid Compute',           status:'Aceptado',              totalValue:212000, lineCount:18, ownerName:'Ana Martínez',     createdDate:'2026-04-10' },
            { id:'q4',  quoteNumber:'QB-2026-0215', oppName:'Repsol – Edge Compute Refinerías',         status:'Presentado al Cliente', totalValue:148000, lineCount:12, ownerName:'Javier Fernández', createdDate:'2026-04-09' },
            { id:'q5',  quoteNumber:'QB-2026-0214', oppName:'Mapfre – Modernización Core IT',           status:'Aprobado',              totalValue:96000,  lineCount:9,  ownerName:'Laura Sánchez',    createdDate:'2026-04-08' },
            { id:'q6',  quoteNumber:'QB-2026-0213', oppName:'CaixaBank – Datacenter Tier-3',            status:'Cerrado Ganado',        totalValue:324000, lineCount:22, ownerName:'María García',     createdDate:'2026-04-07' },
            { id:'q7',  quoteNumber:'QB-2026-0212', oppName:'Inditex – Plataforma E-commerce GenAI',    status:'En Revisión',           totalValue:412000, lineCount:28, ownerName:'Pedro Navarro',    createdDate:'2026-03-15' },
            { id:'q8',  quoteNumber:'QB-2026-0211', oppName:'Acciona Energía – HPC Wind Forecast',      status:'Contraoferta',          totalValue:158000, lineCount:13, ownerName:'Elena Torres',     createdDate:'2026-03-08' },
            { id:'q9',  quoteNumber:'QB-2026-0210', oppName:'Santander – Hybrid Cloud LATAM',           status:'Cerrado Ganado',        totalValue:276000, lineCount:19, ownerName:'Carlos Rodríguez', createdDate:'2026-02-20' },
            { id:'q10', quoteNumber:'QB-2026-0209', oppName:'Endesa – AI Predictive Maintenance',       status:'Aceptado',              totalValue:198000, lineCount:14, ownerName:'Ana Martínez',     createdDate:'2026-02-14' },
            { id:'q11', quoteNumber:'QB-2026-0208', oppName:'Ferrovial – Edge IoT Construcción',        status:'Rechazado',             totalValue:62000,  lineCount:6,  ownerName:'Javier Fernández', createdDate:'2026-01-28' },
            { id:'q12', quoteNumber:'QB-2026-0207', oppName:'Naturgy – Grid Modernization Phase 2',     status:'Pendiente Aprobación',  totalValue:142000, lineCount:11, ownerName:'Laura Sánchez',    createdDate:'2026-01-15' },
            { id:'q13', quoteNumber:'QB-2026-0206', oppName:'NTT Data – MSP Partner Bundle Q4',         status:'Revisión Legal',        totalValue:486000, lineCount:34, ownerName:'María García',     createdDate:'2025-12-10' },
            { id:'q14', quoteNumber:'QB-2026-0205', oppName:'Indra – Defensa HPC Cluster',              status:'Cerrado Ganado',        totalValue:328000, lineCount:24, ownerName:'Pedro Navarro',    createdDate:'2025-11-22' },
            { id:'q15', quoteNumber:'QB-2026-0204', oppName:'Capgemini – Q-Drive Migration POC',        status:'Expirado',              totalValue:84000,  lineCount:8,  ownerName:'Elena Torres',     createdDate:'2025-10-18' }
        ]
    }
};

function _n(v) { return Number(v || 0); }

export default class QbQuoteDashboard extends NavigationMixin(LightningElement) {
    @track selectedPeriod = 'THIS_QUARTER';
    @track activeStatusFilter = '';
    @track sortField = 'createdDate';
    @track sortDirection = 'desc';
    _loaded = false;

    connectedCallback() {
        // eslint-disable-next-line @lwc/lwc/no-async-operation
        setTimeout(() => { this._loaded = true; }, 600);
    }
    get isLoading() { return !this._loaded; }
    get hasError() { return false; }
    get hasData() { return this._loaded; }
    get _d() { return DATA[this.selectedPeriod] || DATA.ALL; }

    get currentDateFormatted() {
        return new Date().toLocaleDateString('es-ES', { weekday:'long', year:'numeric', month:'long', day:'numeric' });
    }

    get periodOptions() {
        return [
            { label:'Este Mes', value:'THIS_MONTH' },
            { label:'Este Trimestre', value:'THIS_QUARTER' },
            { label:'Este Año', value:'THIS_YEAR' },
            { label:'Todo', value:'ALL' }
        ].map(o => ({ ...o, isActive: o.value === this.selectedPeriod,
            cssClass: 'period-tab' + (o.value === this.selectedPeriod ? ' period-tab--active' : '') }));
    }
    handlePeriodChange(event) { this.selectedPeriod = event.currentTarget.dataset.period; this.activeStatusFilter = ''; }
    handleRetry() { this._loaded = false; this.connectedCallback(); }

    // ═══ KPIs ═══
    get formattedPipeline()   { return this._fc(this._d.pipeline); }
    get formattedClosedWon()  { return this._fc(this._d.closedWon); }
    get acceptedCount()       { return this._d.accepted; }
    get totalQuotesFormatted(){ return this._d.totalQ; }
    get formattedWinRate()    { return this._d.winRate.toFixed(1)+'%'; }
    get formattedAvgDeal()    { return this._fc(this._d.avgDeal); }
    get formattedAvgDiscount(){ return this._d.avgDisc.toFixed(1)+'%'; }
    get formattedAvgDays()    { return this._d.avgDays.toString(); }
    get pipelineTrendIcon()   { return 'utility:arrowup'; }
    get pipelineTrendClass()  { return 'trend--positive'; }
    get pipelineTrendText()   { return this._d.trend+' vs anterior'; }
    get quotesTrendIcon()     { return 'utility:arrowup'; }
    get quotesTrendClass()    { return 'trend--positive'; }
    get quotesTrendText()     { return this._d.trendQ+' vs anterior'; }
    get winRateGaugeStyle()   { const w=this._d.winRate; return `width:${w}%;background:${w>=45?'#10b981':w>=35?'#f59e0b':'#ef4444'}`; }
    get hasMonthlyTrend()     { return true; }
    get pipelineSparkline() {
        const vals = this._d.months.map(m => m.totalValue);
        if (vals.length < 2) return '';
        const mx=Math.max(...vals), mn=Math.min(...vals), rg=mx-mn||1, s=120/(vals.length-1);
        return vals.map((v,i)=>`${(i*s).toFixed(1)},${(32-((v-mn)/rg)*28-2).toFixed(1)}`).join(' ');
    }

    // ═══ STATUS PIPELINE ═══
    get hasStatusData() { return true; }
    get computedStatusSegments() {
        const raw = this._d.statuses;
        const mx = Math.max(...raw.map(s=>s.totalValue),1);
        return raw.map(s => { const c=STATUS_COLORS[s.status]||DEFAULT_SC; const pct=Math.max(4,(s.totalValue/mx)*100);
            return {...s, formattedValue:this._fc(s.totalValue), badgeStyle:`background:${c.bg};color:${c.text}`, barStyle:`width:${pct}%`}; });
    }
    handleStatusFilter(event) { const st=event.currentTarget.dataset.status; this.activeStatusFilter=this.activeStatusFilter===st?'':st; }
    clearStatusFilter() { this.activeStatusFilter=''; }

    // ═══ MONTHLY ═══
    get computedMonthlyBars() {
        const data=this._d.months; const mx=Math.max(...data.map(d=>d.totalValue),1);
        return data.map(d => { const tPct=Math.max(3,(d.totalValue/mx)*100); const wPct=Math.max(0,(d.wonCount/(d.quoteCount||1))*d.totalValue/mx*100);
            return {...d, formattedValue:this._fcs(d.totalValue), totalBarStyle:`height:${tPct}%`, wonBarStyle:`height:${wPct}%`,
                tooltip:`${d.monthLabel}: ${d.quoteCount} quotes (${d.wonCount} ganados) — ${this._fc(d.totalValue)}`}; });
    }

    // ═══ AGING ═══
    get computedAgingBuckets() {
        const raw=this._d.aging; const mx=Math.max(...raw.map(b=>b.count),1);
        return raw.map(b=>({...b, barStyle:`width:${Math.max(5,(b.count/mx)*100)}%`, barClass:'aging-bar-fill'}));
    }
    get agingTotalOpen() { return this._d.agingTotal; }

    // ═══ TOP PRODUCTS ═══
    get hasProducts() { return true; }
    get computedTopProducts() {
        return this._d.products.map((p,i)=>({...p, rank:i+1, formattedRevenue:this._fc(p.totalRevenue),
            formattedQty:Math.round(p.totalQuantity).toLocaleString('es-ES'), hasDiscount:p.avgDiscount>0, formattedDiscount:Number(p.avgDiscount).toFixed(1)}));
    }

    // ═══ PACKS ═══
    get computedPacks() { return this._d.packs.map(p=>({...p, formattedRevenue:this._fc(p.revenue)})); }

    // ═══ UPSELL ═══
    get computedUpsellMetrics() { const u=this._d.upsell; return { upsellRevenue:this._fc(u.upsellRev), upsellRate:u.upsellRate, crossSellRevenue:this._fc(u.crossRev),
        crossSellRate:u.crossRate, avgItemsPerQuote:u.avgItems, repeatCustomerRate:u.repeat }; }
    get computedCrossSellPairs() { return this._d.crossPairs; }

    // ═══ AI ═══
    get computedAiMetrics() { const a=this._d.ai; return { totalRecommendations:a.total, acceptanceRate:a.rate, revenueFromAi:this._fc(a.revenue) }; }
    get computedAiRecommendations() { return this._d.aiRows.map(r=>({...r, revenue:this._fc(r.revenue)})); }

    // ═══ DISCOUNTS ═══
    get computedDiscountBuckets() {
        return this._d.discBuckets.map((d,i)=>{ const color=DISC_COLORS[i]||'#94a3b8';
            return {...d, formattedPct:Math.round(d.percentage)+'%', gaugeStyle:`background:conic-gradient(${color} ${d.percentage*3.6}deg, #e2e8f0 0)`, ariaLabel:`${d.label}: ${Math.round(d.percentage)}%`}; });
    }
    get computedDiscountByType() {
        return this._d.discTypes.map(dt=>({...dt, impact:this._fc(dt.impact), barWidth:`width:${Math.min(90,Math.max(10,dt.quotes*1.3))}%`}));
    }

    // ═══ REPS ═══
    get hasReps() { return true; }
    get computedRepLeaderboard() {
        const reps=this._d.reps; const mx=Math.max(...reps.map(r=>r.totalValue),1);
        return reps.map((r,i)=>{ const color=POS_COLORS[i]||'#94a3b8'; const w=r.repName.split(' '); const ini=(w[0][0]+w[1][0]).toUpperCase();
            return {...r, position:i+1, initials:ini, formattedValue:this._fc(r.totalValue), formattedWinRate:Number(r.winRate).toFixed(0)+'%',
                barStyle:`width:${Math.max(5,(r.totalValue/mx)*100)}%;background:${color}`, avatarStyle:`background:${color}`}; });
    }

    // ═══ TABLE ═══
    get filteredQuotes() { let q=this._d.quotes; if(this.activeStatusFilter){q=q.filter(x=>x.status===this.activeStatusFilter);} return this._sortQ(q); }
    get hasFilteredQuotes() { return this.filteredQuotes.length>0; }
    get displayedQuotes() {
        return this.filteredQuotes.map(q=>{ const c=STATUS_COLORS[q.status]||DEFAULT_SC;
            return {...q, formattedValue:this._fc(q.totalValue), formattedDate:new Date(q.createdDate).toLocaleDateString('es-ES',{day:'2-digit',month:'short'}), statusBadgeStyle:`background:${c.bg};color:${c.text}`}; });
    }
    handleSort(event) { const f=event.currentTarget.dataset.field; if(this.sortField===f){this.sortDirection=this.sortDirection==='asc'?'desc':'asc';}else{this.sortField=f;this.sortDirection='desc';} }
    get sortIcon() { return this.sortDirection==='asc'?'utility:arrowup':'utility:arrowdown'; }
    get isSortQuoteNumber(){return this.sortField==='quoteNumber';}get isSortStatus(){return this.sortField==='status';}get isSortTotalValue(){return this.sortField==='totalValue';}get isSortCreatedDate(){return this.sortField==='createdDate';}
    _sortQ(quotes) { const f=this.sortField,dir=this.sortDirection==='asc'?1:-1; return[...quotes].sort((a,b)=>{let vA=a[f],vB=b[f];if(vA==null)vA='';if(vB==null)vB='';if(typeof vA==='number')return(vA-vB)*dir;if(f==='createdDate')return(new Date(vA)-new Date(vB))*dir;return String(vA).localeCompare(String(vB))*dir;}); }
    handleQuoteClick(event) { const qid=event.currentTarget.dataset.id; if(qid){this[NavigationMixin.Navigate]({type:'standard__recordPage',attributes:{recordId:qid,objectApiName:'Quote',actionName:'view'}});} }
    handleKpiClick() {}

    // ═══ FORMAT ═══
    _fc(v) { v=_n(v); if(v===0)return '0 €'; const neg=v<0?'-':''; const a=Math.abs(v); if(a>=1e6)return neg+Number(a/1e6).toFixed(1)+'M €'; if(a>=1e3)return neg+Math.round(a/1e3).toLocaleString('es-ES')+'K €'; return neg+Math.round(a).toLocaleString('es-ES')+' €'; }
    _fcs(v) { v=_n(v); if(v===0)return''; if(Math.abs(v)>=1e6)return Number(v/1e6).toFixed(1)+'M'; if(Math.abs(v)>=1e3)return Math.round(v/1e3)+'K'; return Math.round(v).toString(); }
}
