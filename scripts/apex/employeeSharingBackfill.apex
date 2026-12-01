Map<Id, Id> employeeUserMap = new Map<Id, Id>();

for (Employee__c employee : [
    SELECT Id, User__c
    FROM Employee__c
    WHERE User__c != null
]) {
    employeeUserMap.put(employee.Id, null);
}

if (!employeeUserMap.isEmpty()) {
    LeaveTrackerSharingService.syncEmployeeUserAccess(
        employeeUserMap
    );
}

System.debug('Employee sharing backfill completed.');