/**
 * Cuando una Opportunity pasa a Closed Won, lanza la creación automática
 * de un Contract con el template que corresponda según el routing de
 * OpportunityToContractService (default: FeedzaiMSA; QuantumBit Complete
 * Solution: QuantumBitMSA).
 *
 * - Sólo dispara cuando el cambio es real a Closed Won (IsClosed && IsWon
 *   y el StageName previo no era ya Closed Won), para no duplicar contratos
 *   en updates posteriores.
 * - Toda la lógica vive en OpportunityToContractService.
 */
trigger OpportunityCloseWonToContractTrigger on Opportunity (after update) {

    List<Opportunity> closedWon = new List<Opportunity>();

    for (Opportunity opp : Trigger.new) {
        Opportunity prev = Trigger.oldMap.get(opp.Id);
        Boolean wasClosedWon = prev != null && prev.IsClosed && prev.IsWon;
        Boolean isClosedWon  = opp.IsClosed && opp.IsWon;
        if (isClosedWon && !wasClosedWon) {
            closedWon.add(opp);
        }
    }

    if (!closedWon.isEmpty()) {
        OpportunityToContractService.handleClosedWon(closedWon);
    }
}
