@IsTest
private class EmployeeLeaveHistoryControllerTest {
  private static User createEmployeeUser(Boolean assignPermission) {
    Profile profile = [
      SELECT Id
      FROM Profile
      WHERE Name = 'Standard Platform User'
      LIMIT 1
    ];

    String uniqueUsername =
      'elt.employee.' +
      UserInfo.getOrganizationId() +
      '.' +
      String.valueOf(Datetime.now().getTime()) +
      '.' +
      String.valueOf(Crypto.getRandomInteger()) +
      '@example.test';

    User employeeUser = new User(
      Alias = 'eltuser',
      Email = uniqueUsername,
      EmailEncodingKey = 'UTF-8',
      LastName = 'Test Employee',
      LanguageLocaleKey = 'en_US',
      LocaleSidKey = 'en_US',
      ProfileId = profile.Id,
      TimeZoneSidKey = 'Asia/Kolkata',
      Username = uniqueUsername
    );

    insert employeeUser;

    if (assignPermission) {
      PermissionSet employeePermission = [
        SELECT Id
        FROM PermissionSet
        WHERE Label = 'ELT Employee Permission Set'
        LIMIT 1
      ];

      insert new PermissionSetAssignment(
        AssigneeId = employeeUser.Id,
        PermissionSetId = employeePermission.Id
      );
    }

    return employeeUser;
  }



private static Employee__c createEmployee(
    User employeeUser,
    Boolean assignManager
) {
    Id managerId = UserInfo.getUserId();
    User adminUser = [
        SELECT Id
        FROM User
        WHERE Id = :UserInfo.getUserId()
    ];

    Employee__c employee = new Employee__c(
        Employee_Name__c = 'Test Employee',
        Employee_Email__c = 'employee' +
            String.valueOf(Crypto.getRandomInteger()) +
            '@example.test',
        Employee_Code__c = 'TEST001',
        Department__c = 'Engineering',
        Job_Title__c = 'Developer',
        Joining_Date__c = Date.today(),
        Status__c = 'Active',
        User__c = employeeUser.Id,
        Manager__c = assignManager ? managerId : null
    );

    // Create business records as the test-running administrator.
    System.runAs(adminUser) {
        insert employee;

        insert new Employee__Share(
            ParentId = employee.Id,
            UserOrGroupId = employeeUser.Id,
            AccessLevel = 'Read',
            RowCause =
                Schema.Employee__Share.RowCause.Employee_Access__c
        );
    }

    return employee;
}

  private static void assertSubmissionFails(
    String leaveType,
    Date fromDate,
    Date toDate,
    String reason
  ) {
    Boolean exceptionThrown = false;

    try {
      EmployeeLeaveHistoryController.submitLeaveRequest(
        leaveType,
        fromDate,
        toDate,
        reason
      );
    } catch (AuraHandledException e) {
      exceptionThrown = true;
    }

    System.assert(exceptionThrown, 'Expected the leave submission to fail.');
  }

  @IsTest
  static void submitLeaveRequest_success() {
    User employeeUser = createEmployeeUser(true);
    Employee__c employee = createEmployee(employeeUser, true);

    System.runAs(employeeUser) {
      Test.startTest();

      Id requestId = EmployeeLeaveHistoryController.submitLeaveRequest(
        'Casual Leave',
        Date.newInstance(2026, 12, 10),
        Date.newInstance(2026, 12, 11),
        'Personal work'
      );

      Test.stopTest();

      Leave_Request__c request = [
        SELECT
          Id,
          Employee__c,
          Manager__c,
          Leave_Type__c,
          From_Date__c,
          To_Date__c,
          Reason__c,
          Status__c,
          Total_Days__c
        FROM Leave_Request__c
        WHERE Id = :requestId
      ];

      System.assertEquals(employee.Id, request.Employee__c);
      System.assertEquals(employee.Manager__c, request.Manager__c);
      System.assertEquals('Casual Leave', request.Leave_Type__c);
      System.assertEquals('Pending Manager Approval', request.Status__c);
      System.assertEquals('Personal work', request.Reason__c);
      System.assertNotEquals(null, request.Total_Days__c);
    }
  }

  @IsTest
  static void submitLeaveRequest_missingLeaveType() {
    User employeeUser = createEmployeeUser(true);
    createEmployee(employeeUser, true);

    System.runAs(employeeUser) {
      Test.startTest();

      assertSubmissionFails(
        null,
        Date.today().addDays(5),
        Date.today().addDays(6),
        'Personal work'
      );

      Test.stopTest();
    }
  }

  @IsTest
  static void submitLeaveRequest_missingDates() {
    User employeeUser = createEmployeeUser(true);
    createEmployee(employeeUser, true);

    System.runAs(employeeUser) {
      Test.startTest();

      assertSubmissionFails(
        'Casual Leave',
        null,
        Date.today().addDays(6),
        'Personal work'
      );

      Test.stopTest();
    }
  }

  @IsTest
  static void submitLeaveRequest_invalidDateRange() {
    User employeeUser = createEmployeeUser(true);
    createEmployee(employeeUser, true);

    System.runAs(employeeUser) {
      Test.startTest();

      assertSubmissionFails(
        'Casual Leave',
        Date.today().addDays(10),
        Date.today().addDays(5),
        'Personal work'
      );

      Test.stopTest();
    }
  }

  @IsTest
  static void submitLeaveRequest_missingReason() {
    User employeeUser = createEmployeeUser(true);
    createEmployee(employeeUser, true);

    System.runAs(employeeUser) {
      Test.startTest();

      assertSubmissionFails(
        'Casual Leave',
        Date.today().addDays(5),
        Date.today().addDays(6),
        ' '
      );

      Test.stopTest();
    }
  }

  @IsTest
  static void submitLeaveRequest_invalidLeaveType() {
    User employeeUser = createEmployeeUser(true);
    createEmployee(employeeUser, true);

    System.runAs(employeeUser) {
      Test.startTest();

      assertSubmissionFails(
        'Emergency Leave',
        Date.today().addDays(5),
        Date.today().addDays(6),
        'Personal work'
      );

      Test.stopTest();
    }
  }

  @IsTest
  static void submitLeaveRequest_withoutPermission() {
    User employeeUser = createEmployeeUser(false);

    System.runAs(employeeUser) {
      Test.startTest();

      Boolean exceptionThrown = false;

      try {
        EmployeeLeaveHistoryController.submitLeaveRequest(
          'Casual Leave',
          Date.today().addDays(5),
          Date.today().addDays(6),
          'Personal work'
        );
      } catch (AuraHandledException e) {
        exceptionThrown = true;
      }

      Test.stopTest();

      System.assert(
        exceptionThrown,
        'User without permission must not submit leave.'
      );
    }
  }

  @IsTest
  static void submitLeaveRequest_withoutEmployeeRecord() {
    User employeeUser = createEmployeeUser(true);

    System.runAs(employeeUser) {
      Test.startTest();

      Boolean exceptionThrown = false;

      try {
        EmployeeLeaveHistoryController.submitLeaveRequest(
          'Casual Leave',
          Date.today().addDays(5),
          Date.today().addDays(6),
          'Personal work'
        );
      } catch (AuraHandledException e) {
        exceptionThrown = true;
      }

      Test.stopTest();

      System.assert(
        exceptionThrown,
        'Submission must fail when no Employee record is linked.'
      );
    }
  }

  @IsTest
  static void submitLeaveRequest_withoutManager() {
    User employeeUser = createEmployeeUser(true);
    createEmployee(employeeUser, false);

    System.runAs(employeeUser) {
      Test.startTest();

      Boolean exceptionThrown = false;

      try {
        EmployeeLeaveHistoryController.submitLeaveRequest(
          'Casual Leave',
          Date.today().addDays(5),
          Date.today().addDays(6),
          'Personal work'
        );
      } catch (AuraHandledException e) {
        exceptionThrown = true;
      }

      Test.stopTest();

      System.assert(
        exceptionThrown,
        'Submission must fail when no manager is assigned.'
      );
    }
  }
}
