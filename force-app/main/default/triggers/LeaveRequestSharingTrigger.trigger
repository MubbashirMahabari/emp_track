
trigger LeaveRequestSharingTrigger on Leave_Request__c (after insert) {

    // 1. Existing manager-sharing logic
    for (Leave_Request__c request : Trigger.new) {

        if (request.Manager__c == null) {
            continue;
        }

        String accessLevel =
            request.Status__c == 'Pending Manager Approval'
                ? 'Edit'
                : 'Read';

        LeaveTrackerSharingService.shareLeaveRequestWithManager(
            request.Id,
            request.Manager__c,
            accessLevel
        );
    }

    // 2. Employee self-sharing logic
    Set<Id> employeeIds = new Set<Id>();

    for (Leave_Request__c request : Trigger.new) {
        if (request.Employee__c != null) {
            employeeIds.add(request.Employee__c);
        }
    }

    if (!employeeIds.isEmpty()) {
        Map<Id, Id> employeeMap = new Map<Id, Id>();

        for (Id employeeId : employeeIds) {
            employeeMap.put(employeeId, null);
        }

        LeaveTrackerSharingService.syncEmployeeUserAccess(
            employeeMap
        );
    }
}
