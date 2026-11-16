public without sharing class LeaveTrackerSharingBackfillBatch
    implements Database.Batchable<SObject> {

    public Database.QueryLocator start(Database.BatchableContext context) {
        return Database.getQueryLocator([
            SELECT Id, Manager__c
            FROM Employee__c
            WHERE Manager__c != null
        ]);
    }

    public void execute(
        Database.BatchableContext context,
        List<SObject> scope
    ) {
        for (SObject record : scope) {
            Employee__c employee = (Employee__c) record;

            LeaveTrackerSharingService.syncEmployeeManagerAccess(
                employee.Id,
                null,
                employee.Manager__c
            );
        }
    }

    public void finish(Database.BatchableContext context) {
        System.debug('Employee manager sharing backfill completed.');
    }
}