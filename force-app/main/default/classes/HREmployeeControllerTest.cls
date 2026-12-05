@IsTest
private class HREmployeeControllerTest {
  // -----------------------------------------
  // Create test user
  // -----------------------------------------

  private static User createUser(Boolean assignHRPermission) {
    Profile profileRecord = [
      SELECT Id
      FROM Profile
      WHERE Name = 'Standard Platform User'
      LIMIT 1
    ];

    String uniqueValue =
      String.valueOf(DateTime.now().getTime()) +
      String.valueOf(Math.abs(Crypto.getRandomInteger()));

    User testUser = new User(
      FirstName = 'HR',
      LastName = 'Test',
      Alias = 'hrtest',
      Email = 'hrtest' + uniqueValue + '@example.com',
      Username = 'hrtest' + uniqueValue + '@example.com',
      CommunityNickname = 'hrtest' + uniqueValue,
      ProfileId = profileRecord.Id,
      TimeZoneSidKey = 'Asia/Kolkata',
      LocaleSidKey = 'en_US',
      EmailEncodingKey = 'UTF-8',
      LanguageLocaleKey = 'en_US'
    );

    insert testUser;

    if (assignHRPermission) {
      PermissionSet hrPermissionSet = [
        SELECT Id
        FROM PermissionSet
        WHERE Name = 'ELT_HR_Permission_Set'
        LIMIT 1
      ];

      insert new PermissionSetAssignment(
        AssigneeId = testUser.Id,
        PermissionSetId = hrPermissionSet.Id
      );
    }

    return testUser;
  }

  // -----------------------------------------
  // Create Employee test data
  // -----------------------------------------

  private static Employee__c buildEmployee(String code, Id linkedUserId) {
    return new Employee__c(
      Employee_Name__c = 'Test Employee',
      Employee_Code__c = code,
      Employee_Email__c = code.toLowerCase() + '@example.com',
      Department__c = 'Engineering',
      Job_Title__c = 'Software Developer',
      Joining_Date__c = Date.today(),
      Status__c = 'Active',
      Manager__c = UserInfo.getUserId(),
      User__c = linkedUserId
    );
  }

  // -----------------------------------------
  // Test employee creation without User
  // -----------------------------------------

  @IsTest
  static void createEmployeeWithoutUser() {
    User hrUser = createUser(true);

    System.runAs(hrUser) {
      Test.startTest();

      Id employeeId = HREmployeeController.createEmployee(
        buildEmployee('HR001', null)
      );

      Test.stopTest();

      Employee__c createdEmployee = [
        SELECT
          Id,
          Employee_Name__c,
          Employee_Code__c,
          Employee_Email__c,
          Status__c,
          User__c
        FROM Employee__c
        WHERE Id = :employeeId
      ];

      System.assertEquals('Test Employee', createdEmployee.Employee_Name__c);

      System.assertEquals('HR001', createdEmployee.Employee_Code__c);

      System.assertEquals('Active', createdEmployee.Status__c);

      System.assertEquals(null, createdEmployee.User__c);
    }
  }

  // -----------------------------------------
  // Test employee creation with User
  // -----------------------------------------

  @IsTest
  static void createEmployeeWithUser() {
    User hrUser = createUser(true);
    User employeeUser = createUser(false);

    System.runAs(hrUser) {
      Test.startTest();

      Id employeeId = HREmployeeController.createEmployee(
        buildEmployee('HR002', employeeUser.Id)
      );

      Test.stopTest();

      Employee__c createdEmployee = [
        SELECT Id, User__c
        FROM Employee__c
        WHERE Id = :employeeId
      ];

      System.assertEquals(employeeUser.Id, createdEmployee.User__c);
    }
  }

  // -----------------------------------------
  // Test employee update
  // -----------------------------------------

  @IsTest
  static void updateEmployeeSuccess() {
    User hrUser = createUser(true);

    System.runAs(hrUser) {
      Employee__c employee = buildEmployee('HR003', null);

      insert employee;

      employee.Employee_Name__c = 'Updated Employee';
      employee.Job_Title__c = 'Senior Developer';
      employee.Department__c = 'Finance';

      Test.startTest();

      HREmployeeController.updateEmployee(employee);

      Test.stopTest();

      Employee__c updatedEmployee = [
        SELECT Employee_Name__c, Job_Title__c, Department__c
        FROM Employee__c
        WHERE Id = :employee.Id
      ];

      System.assertEquals('Updated Employee', updatedEmployee.Employee_Name__c);

      System.assertEquals('Senior Developer', updatedEmployee.Job_Title__c);

      System.assertEquals('Finance', updatedEmployee.Department__c);
    }
  }

  // -----------------------------------------
  // Test duplicate User mapping
  // -----------------------------------------

  @IsTest
  static void duplicateUserMappingRejected() {
    User hrUser = createUser(true);
    User employeeUser = createUser(false);

    System.runAs(hrUser) {
      Employee__c existingEmployee = buildEmployee('HR004', employeeUser.Id);

      insert existingEmployee;

      Boolean exceptionThrown = false;

      Test.startTest();

      try {
        HREmployeeController.createEmployee(
          buildEmployee('HR005', employeeUser.Id)
        );
      } catch (AuraHandledException e) {
        exceptionThrown = true;
      }

      Test.stopTest();

      System.assertEquals(
        true,
        exceptionThrown,
        'A Salesforce User must not be linked to multiple employees.'
      );
    }
  }

  // -----------------------------------------
  // Test employee listing
  // -----------------------------------------

  @IsTest
  static void getEmployeesSuccess() {
    User hrUser = createUser(true);

    System.runAs(hrUser) {
      insert buildEmployee('HR006', null);

      Test.startTest();

      List<Employee__c> employees = HREmployeeController.getEmployees(
        'Test Employee'
      );

      Test.stopTest();

      System.assert(
        !employees.isEmpty(),
        'Employee records should be returned.'
      );
    }
  }

  // -----------------------------------------
  // Test Salesforce User options
  // -----------------------------------------

  @IsTest
  static void getEmployeeOptionsSuccess() {
    User hrUser = createUser(true);

    System.runAs(hrUser) {
      Test.startTest();

      List<HREmployeeController.Option> options = HREmployeeController.getEmployeeOptions();

      Test.stopTest();

      System.assert(
        !options.isEmpty(),
        'Active Salesforce Users should be returned.'
      );
    }
  }

  // -----------------------------------------
  // Test picklist options
  // -----------------------------------------

  @IsTest
  static void getPicklistOptionsSuccess() {
    User hrUser = createUser(true);

    System.runAs(hrUser) {
      Test.startTest();

      Map<String, List<HREmployeeController.Option>> options = HREmployeeController.getPicklistOptions();

      Test.stopTest();

      System.assert(options.containsKey('department'));
      System.assert(options.containsKey('status'));

      System.assert(!options.get('department').isEmpty());
      System.assert(!options.get('status').isEmpty());
    }
  }

  // -----------------------------------------
  // Test unauthorized user
  // -----------------------------------------

  @IsTest
  static void unauthorizedUserRejected() {
    User ordinaryUser = createUser(false);

    System.runAs(ordinaryUser) {
      Boolean exceptionThrown = false;

      Test.startTest();

      try {
        HREmployeeController.getEmployees(null);
      } catch (AuraHandledException e) {
        exceptionThrown = true;
      }

      Test.stopTest();

      System.assertEquals(
        true,
        exceptionThrown,
        'Users without HR permission must not manage employees.'
      );
    }
  }
}
