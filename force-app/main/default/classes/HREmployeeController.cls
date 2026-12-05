public with sharing class HREmployeeController {
  // -----------------------------------------
  // Authorization
  // -----------------------------------------

  private static void checkHRPermission() {
    if (!FeatureManagement.checkPermission('ELT_Manage_Employees')) {
      throw new AuraHandledException(
        'You are not authorized to manage employee records.'
      );
    }
  }

  // -----------------------------------------
  // Picklist option wrapper
  // -----------------------------------------

  public class Option {
    @AuraEnabled
    public String label { get; set; }
    @AuraEnabled
    public String value { get; set; }

    public Option(String label, String value) {
      this.label = label;
      this.value = value;
    }
  }

  // -----------------------------------------
  // Get Employees
  // -----------------------------------------

  @AuraEnabled(cacheable=true)
  public static List<Employee__c> getEmployees(String searchKey) {
    checkHRPermission();

    String searchValue =
      '%' +
      (String.isBlank(searchKey) ? '' : searchKey.trim()) +
      '%';

    return [
      SELECT
        Id,
        Name,
        Employee_Name__c,
        Employee_Code__c,
        Employee_Email__c,
        Department__c,
        Job_Title__c,
        Joining_Date__c,
        Status__c,
        Manager__c,
        Manager__r.Name,
        User__c,
        User__r.Name
      FROM Employee__c
      WHERE
        Employee_Name__c LIKE :searchValue
        OR Employee_Code__c LIKE :searchValue
        OR Employee_Email__c LIKE :searchValue
      WITH USER_MODE
      ORDER BY Employee_Name__c
      LIMIT 500
    ];
  }

  // -----------------------------------------
  // Get active Salesforce Users
  // -----------------------------------------

  @AuraEnabled(cacheable=true)
  public static List<Option> getEmployeeOptions() {
    checkHRPermission();

    List<Option> options = new List<Option>();

    for (User userRecord : [
      SELECT Id, Name
      FROM User
      WHERE IsActive = TRUE
      WITH USER_MODE
      ORDER BY Name
      LIMIT 500
    ]) {
      options.add(new Option(userRecord.Name, userRecord.Id));
    }

    return options;
  }

  // -----------------------------------------
  // Get Department and Status options
  // -----------------------------------------

  @AuraEnabled(cacheable=true)
  public static Map<String, List<Option>> getPicklistOptions() {
    checkHRPermission();

    Map<String, List<Option>> result = new Map<String, List<Option>>();

    result.put('department', getFieldOptions(Employee__c.Department__c));

    result.put('status', getFieldOptions(Employee__c.Status__c));

    return result;
  }

  private static List<Option> getFieldOptions(Schema.SObjectField fieldToken) {
    List<Option> options = new List<Option>();

    Schema.DescribeFieldResult fieldDescribe = fieldToken.getDescribe();

    for (Schema.PicklistEntry entry : fieldDescribe.getPicklistValues()) {
      if (entry.isActive()) {
        options.add(new Option(entry.getLabel(), entry.getValue()));
      }
    }

    return options;
  }

  // -----------------------------------------
  // Validate Employee input
  // -----------------------------------------

  private static void validateEmployee(Employee__c employee) {
    if (employee == null) {
      throw new AuraHandledException('Employee information is required.');
    }

    if (String.isBlank(employee.Employee_Name__c)) {
      throw new AuraHandledException('Employee Name is required.');
    }

    if (employee.Employee_Name__c.trim().length() > 50) {
      throw new AuraHandledException(
        'Employee Name cannot exceed 50 characters.'
      );
    }

    if (String.isBlank(employee.Employee_Code__c)) {
      throw new AuraHandledException('Employee Code is required.');
    }

    if (employee.Employee_Code__c.trim().length() > 10) {
      throw new AuraHandledException(
        'Employee Code cannot exceed 10 characters.'
      );
    }

    if (String.isBlank(employee.Employee_Email__c)) {
      throw new AuraHandledException('Employee Email is required.');
    }

    if (
      !String.isBlank(employee.Job_Title__c) &&
      employee.Job_Title__c.length() > 50
    ) {
      throw new AuraHandledException('Job Title cannot exceed 50 characters.');
    }

    if (String.isBlank(employee.Status__c)) {
      employee.Status__c = 'Active';
    }

    if (!new Set<String>{ 'Active', 'Inactive' }.contains(employee.Status__c)) {
      throw new AuraHandledException('Invalid employee status.');
    }

    if (!String.isBlank(employee.Department__c)) {
      Set<String> allowedDepartments = new Set<String>{
        'Engineering',
        'Finance',
        'HR',
        'Marketing',
        'Operations',
        'Sales'
      };

      if (!allowedDepartments.contains(employee.Department__c)) {
        throw new AuraHandledException('Invalid department selected.');
      }
    }

    employee.Employee_Name__c = employee.Employee_Name__c.trim();

    employee.Employee_Code__c = employee.Employee_Code__c.trim();

    employee.Employee_Email__c = employee.Employee_Email__c.trim();
  }

  // -----------------------------------------
  // Validate Salesforce User mapping
  // -----------------------------------------

  private static void validateUserMapping(Id userId, Id employeeId) {
    if (userId == null) {
      return;
    }

    List<Employee__c> existingEmployees = [
      SELECT Id
      FROM Employee__c
      WHERE User__c = :userId AND Id != :employeeId
      WITH USER_MODE
      LIMIT 1
    ];

    if (!existingEmployees.isEmpty()) {
      throw new AuraHandledException(
        'This Salesforce User is already linked to another employee.'
      );
    }
  }

  // -----------------------------------------
  // Create Employee
  // -----------------------------------------

  @AuraEnabled
  public static Id createEmployee(Employee__c employee) {
    checkHRPermission();

    try {
      validateEmployee(employee);
      validateUserMapping(employee.User__c, null);

      insert as user employee;

      return employee.Id;
    } catch (AuraHandledException e) {
      throw e;
    } catch (DmlException e) {
      throw new AuraHandledException(
        'Unable to create employee. Check the employee code, email and required fields.'
      );
    } catch (Exception e) {
      throw new AuraHandledException(
        'Unable to create employee: ' + e.getMessage()
      );
    }
  }

  // -----------------------------------------
  // Update Employee
  // -----------------------------------------

  @AuraEnabled
  public static void updateEmployee(Employee__c employee) {
    checkHRPermission();

    try {
      if (employee == null || employee.Id == null) {
        throw new AuraHandledException('A valid Employee record is required.');
      }

      validateEmployee(employee);
      validateUserMapping(employee.User__c, employee.Id);

      update as user employee;
    } catch (AuraHandledException e) {
      throw e;
    } catch (DmlException e) {
      throw new AuraHandledException(
        'Unable to update employee. Check the employee code, email and required fields.'
      );
    } catch (Exception e) {
      throw new AuraHandledException(
        'Unable to update employee: ' + e.getMessage()
      );
    }
  }
}
