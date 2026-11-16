@IsTest
private class LeaveTrackerSharingBackfillBatchTest {
  @IsTest
  static void backfillSharesEmployeesWithManagers() {
    // Create a manager user.
    Profile standardProfile = [
      SELECT Id
      FROM Profile
      WHERE Name = 'Standard User'
      LIMIT 1
    ];

    String uniqueUsername =
      'backfill.manager.' +
      UserInfo.getOrganizationId() +
      '.' +
      String.valueOf(Datetime.now().getTime()) +
      '.' +
      String.valueOf(Crypto.getRandomInteger()) +
      '@example.test';

    User manager = new User(
      FirstName = 'Test',
      LastName = 'Manager',
      Alias = 'tmanager',
      Email = 'backfill.manager@example.test',
      Username = uniqueUsername,
      ProfileId = standardProfile.Id,
      TimeZoneSidKey = 'Asia/Kolkata',
      LocaleSidKey = 'en_US',
      EmailEncodingKey = 'UTF-8',
      LanguageLocaleKey = 'en_US'
    );
    insert manager;

    // Employee with a manager.
    Employee__c employeeWithManager = new Employee__c(
      Employee_Name__c = 'Employee With Manager',
      Employee_Email__c = 'employee1@example.test',
      Employee_Code__c = 'BACK001',
      Status__c = 'Active',
      Manager__c = manager.Id
    );

    // Employee without a manager.
    Employee__c employeeWithoutManager = new Employee__c(
      Employee_Name__c = 'Employee Without Manager',
      Employee_Email__c = 'employee2@example.test',
      Employee_Code__c = 'BACK002',
      Status__c = 'Active'
    );

    insert new List<Employee__c>{ employeeWithManager, employeeWithoutManager };

    // Create a pending leave request for the employee.
    Leave_Request__c pendingRequest = new Leave_Request__c(
      Employee__c = employeeWithManager.Id,
      Manager__c = manager.Id,
      From_Date__c = Date.today().addDays(1),
      To_Date__c = Date.today().addDays(2),
      Leave_Type__c = 'Casual Leave',
      Reason__c = 'Testing manager sharing',
      Status__c = 'Pending Manager Approval'
    );
    insert pendingRequest;

    // Create a leave balance for the employee.
    Leave_Balance__c leaveBalance = new Leave_Balance__c(
      Employee__c = employeeWithManager.Id,
      Year__c = String.valueOf(Date.today().year()),
      Casual_Leave__c = 12,
      Sick_Leave__c = 10,
      Annual_Leave__c = 15,
      Used_Leave__c = 0
    );

    insert leaveBalance;
    Test.startTest();

    Database.executeBatch(new LeaveTrackerSharingBackfillBatch(), 1);

    Test.stopTest();

    // Confirm the manager received access to the first employee.
    List<Employee__Share> managerShares = [
      SELECT Id, ParentId, UserOrGroupId, AccessLevel, RowCause
      FROM Employee__Share
      WHERE
        ParentId = :employeeWithManager.Id
        AND UserOrGroupId = :manager.Id
        AND RowCause = 'Manager_Access__c'
    ];

    System.assertEquals(
      1,
      managerShares.size(),
      'The batch should create one manager sharing record.'
    );

    System.assertEquals(
      'Read',
      managerShares[0].AccessLevel,
      'The manager should receive Read access.'
    );

    // Confirm no manager share was created for the second employee.
    List<Employee__Share> unexpectedShares = [
      SELECT Id
      FROM Employee__Share
      WHERE
        ParentId = :employeeWithoutManager.Id
        AND UserOrGroupId = :manager.Id
        AND RowCause = 'Manager_Access__c'
    ];

    System.assertEquals(
      0,
      unexpectedShares.size(),
      'The batch should skip employees without a manager.'
    );

    // Verify the pending request is assigned to the manager.
    Leave_Request__c updatedRequest = [
      SELECT Id, Manager__c, Status__c
      FROM Leave_Request__c
      WHERE Id = :pendingRequest.Id
    ];

    System.assertEquals(
      manager.Id,
      updatedRequest.Manager__c,
      'The pending request should be assigned to the employee manager.'
    );

    // Verify the manager has Edit access to the pending request.
    List<Leave_Request__Share> requestShares = [
      SELECT Id, AccessLevel
      FROM Leave_Request__Share
      WHERE
        ParentId = :pendingRequest.Id
        AND UserOrGroupId = :manager.Id
        AND RowCause = 'Manager_Access__c'
    ];

    System.assertEquals(
      1,
      requestShares.size(),
      'The manager should have a sharing record for the pending request.'
    );

    System.assertEquals(
      'Edit',
      requestShares[0].AccessLevel,
      'The manager should have Edit access to the pending request.'
    );

    // Verify the manager has Read access to the leave balance.
    List<Leave_Balance__Share> balanceShares = [
      SELECT Id, AccessLevel
      FROM Leave_Balance__Share
      WHERE
        ParentId = :leaveBalance.Id
        AND UserOrGroupId = :manager.Id
        AND RowCause = 'Manager_Access__c'
    ];

    System.assertEquals(
      1,
      balanceShares.size(),
      'The manager should have a sharing record for the leave balance.'
    );

    System.assertEquals(
      'Read',
      balanceShares[0].AccessLevel,
      'The manager should have Read access to the leave balance.'
    );
  }
}
