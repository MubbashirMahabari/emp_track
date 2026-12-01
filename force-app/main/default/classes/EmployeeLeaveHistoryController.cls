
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
            WHERE Employee__c = :employee.Id
            AND Year__c = :currentYear
            WITH USER_MODE
            LIMIT 1
        ];

        // 4. Prepare dashboard response.
        DashboardData dashboard = new DashboardData();

        dashboard.employee = employee;
        dashboard.leaveRequests = requests;
        dashboard.leaveBalance = balances.isEmpty()
            ? null
            : balances[0];

        return dashboard;
    }
}