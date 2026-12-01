trigger EmployeeSharingTrigger on Employee__c(after insert, after update) {
  Map<Id, Id> oldUserByEmployee = new Map<Id, Id>();

  if (Trigger.isInsert) {
    for (Employee__c employee : Trigger.new) {
      oldUserByEmployee.put(employee.Id, null);
    }
  }

  if (Trigger.isUpdate) {
    for (Employee__c employee : Trigger.new) {
      Employee__c oldEmployee = Trigger.oldMap.get(employee.Id);

      if (employee.User__c != oldEmployee.User__c) {
        oldUserByEmployee.put(employee.Id, oldEmployee.User__c);
      }
    }
  }

  if (!oldUserByEmployee.isEmpty()) {
    LeaveTrackerSharingService.syncEmployeeUserAccess(oldUserByEmployee);
  }
}
