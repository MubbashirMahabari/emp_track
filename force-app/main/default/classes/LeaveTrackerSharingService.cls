public without sharing class LeaveTrackerSharingService {
  /**
   * Grants the assigned manager Read access to an employee record.
   */
  public static void shareEmployeeWithManager(Id employeeId, Id managerId) {
    if (employeeId == null || managerId == null) {
      throw new LeaveTrackerException(
        'Employee Id and Manager Id are required.'
      );
    }

    // Check whether the share already exists.
    List<Employee__Share> existingShares = [
      SELECT Id
      FROM Employee__Share
      WHERE
        ParentId = :employeeId
        AND UserOrGroupId = :managerId
        AND RowCause = :Schema.Employee__Share.RowCause.Manager_Access__c
      LIMIT 1
    ];

    if (!existingShares.isEmpty()) {
      return;
    }

    Employee__Share employeeShare = new Employee__Share(
      ParentId = employeeId,
      UserOrGroupId = managerId,
      AccessLevel = 'Read',
      RowCause = Schema.Employee__Share.RowCause.Manager_Access__c
    );

    insert employeeShare;
  }

  /**
   * Grants the assigned manager the requested access level.
   * Supports Read and Edit access.
   */
  public static void shareLeaveRequestWithManager(
    Id leaveRequestId,
    Id managerId,
    String accessLevel
  ) {
    if (leaveRequestId == null || managerId == null) {
      throw new LeaveTrackerException(
        'Leave Request Id and Manager Id are required.'
      );
    }

    if (accessLevel != 'Read' && accessLevel != 'Edit') {
      throw new LeaveTrackerException('Access level must be Read or Edit.');
    }

    List<Leave_Request__Share> existingShares = [
      SELECT Id, AccessLevel
      FROM Leave_Request__Share
      WHERE
        ParentId = :leaveRequestId
        AND UserOrGroupId = :managerId
        AND RowCause = :Schema.Leave_Request__Share.RowCause.Manager_Access__c
      LIMIT 1
    ];

    if (!existingShares.isEmpty()) {
      if (existingShares[0].AccessLevel != accessLevel) {
        existingShares[0].AccessLevel = accessLevel;
        update existingShares[0];
      }

      return;
    }

    insert new Leave_Request__Share(
      ParentId = leaveRequestId,
      UserOrGroupId = managerId,
      AccessLevel = accessLevel,
      RowCause = Schema.Leave_Request__Share.RowCause.Manager_Access__c
    );
  }

  /**
   * Grants the assigned manager Edit access to a pending leave request.
   */
  public static void shareLeaveRequestWithManager(
    Id leaveRequestId,
    Id managerId
  ) {
    shareLeaveRequestWithManager(leaveRequestId, managerId, 'Edit');
  }

  /**
   * Grants the assigned manager Read access to a leave balance.
   */
  public static void shareLeaveBalanceWithManager(
    Id leaveBalanceId,
    Id managerId
  ) {
    if (leaveBalanceId == null || managerId == null) {
      throw new LeaveTrackerException(
        'Leave Balance Id and Manager Id are required.'
      );
    }

    List<Leave_Balance__Share> existingShares = [
      SELECT Id, AccessLevel
      FROM Leave_Balance__Share
      WHERE
        ParentId = :leaveBalanceId
        AND UserOrGroupId = :managerId
        AND RowCause = :Schema.Leave_Balance__Share.RowCause.Manager_Access__c
      LIMIT 1
    ];

    if (!existingShares.isEmpty()) {
      if (existingShares[0].AccessLevel != 'Read') {
        existingShares[0].AccessLevel = 'Read';
        update existingShares[0];
      }
      return;
    }

    insert new Leave_Balance__Share(
      ParentId = leaveBalanceId,
      UserOrGroupId = managerId,
      AccessLevel = 'Read',
      RowCause = Schema.Leave_Balance__Share.RowCause.Manager_Access__c
    );
  }

  /**
   * Synchronizes manager access when an employee's manager changes.
   * Also reassigns pending leave requests to the new manager.
   */
  public static void syncEmployeeManagerAccess(
    Id employeeId,
    Id oldManagerId,
    Id newManagerId
  ) {
    if (employeeId == null) {
      throw new LeaveTrackerException('Employee Id is required.');
    }

    // Retrieve all related leave requests.
    List<Leave_Request__c> requests = [
      SELECT Id, Manager__c, Status__c
      FROM Leave_Request__c
      WHERE Employee__c = :employeeId
    ];

    // Retrieve all related leave balances.
    List<Leave_Balance__c> balances = [
      SELECT Id
      FROM Leave_Balance__c
      WHERE Employee__c = :employeeId
    ];

    // Do not remove the old manager while pending requests
    // exist without assigning a replacement manager.
    if (newManagerId == null) {
      for (Leave_Request__c request : requests) {
        if (request.Status__c == 'Pending Manager Approval') {
          throw new LeaveTrackerException(
            'Please assign a new manager before removing the current manager. Pending leave requests exist.'
          );
        }
      }
    }

    // Remove old manager's custom sharing access.
    if (oldManagerId != null && oldManagerId != newManagerId) {
      List<Employee__Share> employeeShares = [
        SELECT Id
        FROM Employee__Share
        WHERE
          ParentId = :employeeId
          AND UserOrGroupId = :oldManagerId
          AND RowCause = :Schema.Employee__Share.RowCause.Manager_Access__c
      ];

      if (!employeeShares.isEmpty()) {
        delete employeeShares;
      }

      Set<Id> requestIds = new Map<Id, Leave_Request__c>(requests).keySet();

      if (!requestIds.isEmpty()) {
        List<Leave_Request__Share> requestShares = [
          SELECT Id
          FROM Leave_Request__Share
          WHERE
            ParentId IN :requestIds
            AND UserOrGroupId = :oldManagerId
            AND RowCause = :Schema.Leave_Request__Share.RowCause.Manager_Access__c
        ];

        if (!requestShares.isEmpty()) {
          delete requestShares;
        }
      }

      Set<Id> balanceIds = new Map<Id, Leave_Balance__c>(balances).keySet();

      if (!balanceIds.isEmpty()) {
        List<Leave_Balance__Share> balanceShares = [
          SELECT Id
          FROM Leave_Balance__Share
          WHERE
            ParentId IN :balanceIds
            AND UserOrGroupId = :oldManagerId
            AND RowCause = :Schema.Leave_Balance__Share.RowCause.Manager_Access__c
        ];

        if (!balanceShares.isEmpty()) {
          delete balanceShares;
        }
      }
    }

    // No new manager means there is nothing more to share.
    if (newManagerId == null) {
      return;
    }

    // Grant the new manager Employee Read access.
    shareEmployeeWithManager(employeeId, newManagerId);

    // Reassign pending requests to the new manager.
    List<Leave_Request__c> requestsToUpdate = new List<Leave_Request__c>();

    for (Leave_Request__c request : requests) {
      if (request.Status__c == 'Pending Manager Approval') {
        if (request.Manager__c != newManagerId) {
          request.Manager__c = newManagerId;
          requestsToUpdate.add(request);
        }

        // Pending requests require Edit access.
        shareLeaveRequestWithManager(request.Id, newManagerId);
      } else {
        // Historical requests receive Read access.
        shareLeaveRequestWithManager(request.Id, newManagerId, 'Read');
      }
    }

    if (!requestsToUpdate.isEmpty()) {
      update requestsToUpdate;
    }

    // Grant the new manager Read access to leave balances.
    for (Leave_Balance__c balance : balances) {
      shareLeaveBalanceWithManager(balance.Id, newManagerId);
    }
  }

  /**
   * Synchronizes employee self-access when Employee__c.User__c
   * is assigned, changed, or cleared.
   *
   * Map key   = Employee record Id
   * Map value = Previous User__c Id (null for newly inserted employees)
   */
  public static void syncEmployeeUserAccess(Map<Id, Id> oldUserByEmployee) {
    if (oldUserByEmployee == null || oldUserByEmployee.isEmpty()) {
      return;
    }

    Set<Id> employeeIds = oldUserByEmployee.keySet();
    Set<Id> userIds = new Set<Id>();

    for (Id oldUserId : oldUserByEmployee.values()) {
      if (oldUserId != null) {
        userIds.add(oldUserId);
      }
    }

    List<Employee__c> employees = [
      SELECT Id, User__c
      FROM Employee__c
      WHERE Id IN :employeeIds
    ];

    Map<Id, Id> newUserByEmployee = new Map<Id, Id>();

    for (Employee__c employee : employees) {
      newUserByEmployee.put(employee.Id, employee.User__c);

      if (employee.User__c != null) {
        userIds.add(employee.User__c);
      }
    }

    if (userIds.isEmpty() && employees.isEmpty()) {
      return;
    }

    Set<String> oldAccessKeys = new Set<String>();

    for (Id employeeId : employeeIds) {
      Id oldUserId = oldUserByEmployee.get(employeeId);
      Id newUserId = newUserByEmployee.get(employeeId);

      if (oldUserId != null && oldUserId != newUserId) {
        oldAccessKeys.add(
          String.valueOf(employeeId) + ':' + String.valueOf(oldUserId)
        );
      }
    }

    if (!oldAccessKeys.isEmpty()) {
      List<Employee__Share> oldEmployeeShares = [
        SELECT Id, ParentId, UserOrGroupId
        FROM Employee__Share
        WHERE
          ParentId IN :employeeIds
          AND UserOrGroupId IN :userIds
          AND RowCause = :Schema.Employee__Share.RowCause.Employee_Access__c
      ];

      List<Employee__Share> employeeSharesToDelete = new List<Employee__Share>();

      for (Employee__Share shareRecord : oldEmployeeShares) {
        String key =
          String.valueOf(shareRecord.ParentId) +
          ':' +
          String.valueOf(shareRecord.UserOrGroupId);

        if (oldAccessKeys.contains(key)) {
          employeeSharesToDelete.add(shareRecord);
        }
      }

      if (!employeeSharesToDelete.isEmpty()) {
        delete employeeSharesToDelete;
      }
    }

    List<Leave_Request__c> requests = [
      SELECT Id, Employee__c
      FROM Leave_Request__c
      WHERE Employee__c IN :employeeIds
    ];

    List<Leave_Balance__c> balances = [
      SELECT Id, Employee__c
      FROM Leave_Balance__c
      WHERE Employee__c IN :employeeIds
    ];

    Set<Id> requestIds = new Set<Id>();
    Set<Id> balanceIds = new Set<Id>();

    for (Leave_Request__c request : requests) {
      requestIds.add(request.Id);
    }

    for (Leave_Balance__c balance : balances) {
      balanceIds.add(balance.Id);
    }

    if (!oldAccessKeys.isEmpty()) {
      List<Leave_Request__Share> oldRequestShares = [
        SELECT Id, ParentId, UserOrGroupId
        FROM Leave_Request__Share
        WHERE
          ParentId IN :requestIds
          AND UserOrGroupId IN :userIds
          AND RowCause = :Schema.Leave_Request__Share.RowCause.Employee_Access__c
      ];

      List<Leave_Request__Share> requestSharesToDelete = new List<Leave_Request__Share>();

      for (Leave_Request__Share shareRecord : oldRequestShares) {
        Id employeeId;

        for (Leave_Request__c request : requests) {
          if (request.Id == shareRecord.ParentId) {
            employeeId = request.Employee__c;
            break;
          }
        }

        String key =
          String.valueOf(employeeId) +
          ':' +
          String.valueOf(shareRecord.UserOrGroupId);

        if (oldAccessKeys.contains(key)) {
          requestSharesToDelete.add(shareRecord);
        }
      }

      if (!requestSharesToDelete.isEmpty()) {
        delete requestSharesToDelete;
      }

      List<Leave_Balance__Share> oldBalanceShares = [
        SELECT Id, ParentId, UserOrGroupId
        FROM Leave_Balance__Share
        WHERE
          ParentId IN :balanceIds
          AND UserOrGroupId IN :userIds
          AND RowCause = :Schema.Leave_Balance__Share.RowCause.Employee_Access__c
      ];

      List<Leave_Balance__Share> balanceSharesToDelete = new List<Leave_Balance__Share>();

      for (Leave_Balance__Share shareRecord : oldBalanceShares) {
        Id employeeId;

        for (Leave_Balance__c balance : balances) {
          if (balance.Id == shareRecord.ParentId) {
            employeeId = balance.Employee__c;
            break;
          }
        }

        String key =
          String.valueOf(employeeId) +
          ':' +
          String.valueOf(shareRecord.UserOrGroupId);

        if (oldAccessKeys.contains(key)) {
          balanceSharesToDelete.add(shareRecord);
        }
      }

      if (!balanceSharesToDelete.isEmpty()) {
        delete balanceSharesToDelete;
      }
    }

    Set<String> existingEmployeeKeys = new Set<String>();
    Set<String> existingRequestKeys = new Set<String>();
    Set<String> existingBalanceKeys = new Set<String>();

    for (Employee__Share shareRecord : [
      SELECT ParentId, UserOrGroupId
      FROM Employee__Share
      WHERE
        ParentId IN :employeeIds
        AND UserOrGroupId IN :userIds
        AND RowCause = :Schema.Employee__Share.RowCause.Employee_Access__c
    ]) {
      existingEmployeeKeys.add(
        String.valueOf(shareRecord.ParentId) +
          ':' +
          String.valueOf(shareRecord.UserOrGroupId)
      );
    }

    if (!requestIds.isEmpty()) {
      for (Leave_Request__Share shareRecord : [
        SELECT ParentId, UserOrGroupId
        FROM Leave_Request__Share
        WHERE
          ParentId IN :requestIds
          AND UserOrGroupId IN :userIds
          AND RowCause = :Schema.Leave_Request__Share.RowCause.Employee_Access__c
      ]) {
        existingRequestKeys.add(
          String.valueOf(shareRecord.ParentId) +
            ':' +
            String.valueOf(shareRecord.UserOrGroupId)
        );
      }
    }

    if (!balanceIds.isEmpty()) {
      for (Leave_Balance__Share shareRecord : [
        SELECT ParentId, UserOrGroupId
        FROM Leave_Balance__Share
        WHERE
          ParentId IN :balanceIds
          AND UserOrGroupId IN :userIds
          AND RowCause = :Schema.Leave_Balance__Share.RowCause.Employee_Access__c
      ]) {
        existingBalanceKeys.add(
          String.valueOf(shareRecord.ParentId) +
            ':' +
            String.valueOf(shareRecord.UserOrGroupId)
        );
      }
    }

    List<Employee__Share> employeeSharesToInsert = new List<Employee__Share>();

    List<Leave_Request__Share> requestSharesToInsert = new List<Leave_Request__Share>();

    List<Leave_Balance__Share> balanceSharesToInsert = new List<Leave_Balance__Share>();

    for (Employee__c employee : employees) {
      Id employeeUserId = employee.User__c;

      if (employeeUserId == null) {
        continue;
      }

      String employeeKey =
        String.valueOf(employee.Id) +
        ':' +
        String.valueOf(employeeUserId);

      if (!existingEmployeeKeys.contains(employeeKey)) {
        employeeSharesToInsert.add(
          new Employee__Share(
            ParentId = employee.Id,
            UserOrGroupId = employeeUserId,
            AccessLevel = 'Read',
            RowCause = Schema.Employee__Share.RowCause.Employee_Access__c
          )
        );
      }

      for (Leave_Request__c request : requests) {
        if (request.Employee__c != employee.Id) {
          continue;
        }

        String requestKey =
          String.valueOf(request.Id) +
          ':' +
          String.valueOf(employeeUserId);

        if (!existingRequestKeys.contains(requestKey)) {
          requestSharesToInsert.add(
            new Leave_Request__Share(
              ParentId = request.Id,
              UserOrGroupId = employeeUserId,
              AccessLevel = 'Read',
              RowCause = Schema.Leave_Request__Share.RowCause.Employee_Access__c
            )
          );
        }
      }

      for (Leave_Balance__c balance : balances) {
        if (balance.Employee__c != employee.Id) {
          continue;
        }

        String balanceKey =
          String.valueOf(balance.Id) +
          ':' +
          String.valueOf(employeeUserId);

        if (!existingBalanceKeys.contains(balanceKey)) {
          balanceSharesToInsert.add(
            new Leave_Balance__Share(
              ParentId = balance.Id,
              UserOrGroupId = employeeUserId,
              AccessLevel = 'Read',
              RowCause = Schema.Leave_Balance__Share.RowCause.Employee_Access__c
            )
          );
        }
      }
    }

    if (!employeeSharesToInsert.isEmpty()) {
      insert employeeSharesToInsert;
    }

    if (!requestSharesToInsert.isEmpty()) {
      insert requestSharesToInsert;
    }

    if (!balanceSharesToInsert.isEmpty()) {
      insert balanceSharesToInsert;
    }
  }
}
