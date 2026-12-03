public with sharing class EmployeeLeaveHistoryController {
  // Dashboard response wrapper
  public class DashboardData {
    @AuraEnabled
    public Employee__c employee { get; set; }

    @AuraEnabled
    public List<Leave_Request__c> leaveRequests { get; set; }

    @AuraEnabled
    public Leave_Balance__c leaveBalance { get; set; }
  }

  /**
   * Retrieves the logged-in employee's dashboard data.
   */
  @AuraEnabled(cacheable=true)
  public static DashboardData getMyLeaveDashboard() {
    // 1. Find the employee linked to the logged-in user.
    List<Employee__c> employees = [
      SELECT Id, Name, Employee_Code__c
      FROM Employee__c
      WHERE User__c = :UserInfo.getUserId()
      WITH USER_MODE
      LIMIT 2
    ];

    if (employees.isEmpty()) {
      throw new AuraHandledException(
        'No employee record is linked to your Salesforce user.'
      );
    }

    if (employees.size() > 1) {
      throw new AuraHandledException(
        'Multiple employee records are linked to your user. Please contact HR.'
      );
    }

    Employee__c employee = employees[0];

    // 2. Retrieve the employee's leave requests.
    List<Leave_Request__c> requests = [
      SELECT
        Id,
        Name,
        Leave_Type__c,
        From_Date__c,
        To_Date__c,
        Total_Days__c,
        Reason__c,
        Status__c,
        Manager_Comment__c,
        Decision_Date__c,
        Manager__r.Name
      FROM Leave_Request__c
      WHERE Employee__c = :employee.Id
      WITH USER_MODE
      ORDER BY CreatedDate DESC
    ];

    // 3. Retrieve current-year leave balance.
    String currentYear = String.valueOf(Date.today().year());

    List<Leave_Balance__c> balances = [
      SELECT
        Id,
        Year__c,
        Casual_Leave__c,
        Sick_Leave__c,
        Annual_Leave__c,
        Used_Leave__c,
        Remaining_Leave__c
      FROM Leave_Balance__c
      WHERE Employee__c = :employee.Id AND Year__c = :currentYear
      WITH USER_MODE
      LIMIT 1
    ];

    // 4. Prepare dashboard response.
    DashboardData dashboard = new DashboardData();

    dashboard.employee = employee;
    dashboard.leaveRequests = requests;
    dashboard.leaveBalance = balances.isEmpty() ? null : balances[0];

    return dashboard;
  }

  @AuraEnabled
  public static Id submitLeaveRequest(
    String leaveType,
    Date fromDate,
    Date toDate,
    String reason
  ) {
    try {
      // 1. Validate logged-in employee permission.
      if (!FeatureManagement.checkPermission('ELT_Create_Leave_Request')) {
        throw new AuraHandledException(
          'You are not authorized to submit leave requests.'
        );
      }

      // 2. Validate inputs.
      if (String.isBlank(leaveType)) {
        throw new AuraHandledException('Please select a leave type.');
      }

      if (fromDate == null || toDate == null) {
        throw new AuraHandledException('Please select both leave dates.');
      }

      if (fromDate > toDate) {
        throw new AuraHandledException(
          'From Date cannot be later than To Date.'
        );
      }

      if (String.isBlank(reason)) {
        throw new AuraHandledException('Please provide a leave reason.');
      }

      // 3. Allow only the three configured leave types.
      Set<String> allowedTypes = new Set<String>{
        'Casual Leave',
        'Sick Leave',
        'Annual Leave'
      };

      if (!allowedTypes.contains(leaveType)) {
        throw new AuraHandledException('Invalid leave type.');
      }

      // 4. Find the employee linked to the logged-in user.
      List<Employee__c> employees = [
        SELECT Id, Manager__c
        FROM Employee__c
        WHERE User__c = :UserInfo.getUserId()
        WITH USER_MODE
        LIMIT 2
      ];

      if (employees.isEmpty()) {
        throw new AuraHandledException(
          'No employee record is linked to your Salesforce user.'
        );
      }

      if (employees.size() > 1) {
        throw new AuraHandledException(
          'Multiple employee records are linked to your user. Please contact HR.'
        );
      }

      Employee__c employee = employees[0];

      if (employee.Manager__c == null) {
        throw new AuraHandledException(
          'No manager is assigned to your employee record. Please contact HR.'
        );
      }

      // 5. Create the leave request.
      Leave_Request__c request = new Leave_Request__c(
        Employee__c = employee.Id,
        Manager__c = employee.Manager__c,
        Leave_Type__c = leaveType,
        From_Date__c = fromDate,
        To_Date__c = toDate,
        Reason__c = reason.trim(),
        Status__c = 'Pending Manager Approval'
      );

      insert request;

      return request.Id;
    } catch (AuraHandledException e) {
      throw e;
    } catch (Exception e) {
      System.debug(
        LoggingLevel.ERROR,
        'Leave submission error: ' + e.getMessage()
      );

      throw new AuraHandledException(
        'Unable to submit your leave request. Please contact HR.'
      );
    }
  }
}
