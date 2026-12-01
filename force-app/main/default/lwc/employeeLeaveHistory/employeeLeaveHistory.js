
import { LightningElement, wire } from 'lwc';
import { refreshApex } from '@salesforce/apex';
import getMyLeaveDashboard from
    '@salesforce/apex/EmployeeLeaveHistoryController.getMyLeaveDashboard';

const COLUMNS = [
    {
        label: 'Leave Type',
        fieldName: 'Leave_Type__c'
    },
    {
        label: 'From Date',
        fieldName: 'From_Date__c',
        type: 'date'
    },
    {
        label: 'To Date',
        fieldName: 'To_Date__c',
        type: 'date'
    },
    {
        label: 'Days',
        fieldName: 'Total_Days__c',
        type: 'number'
    },
    {
        label: 'Status',
        fieldName: 'Status__c'
    },
    {
        label: 'Manager Comment',
        fieldName: 'Manager_Comment__c'
    }
];

export default class EmployeeLeaveHistory extends LightningElement {

    dashboard;
    error;
    wiredDashboardResult;
    isLoading = true;

    selectedStatus = 'All';
    columns = COLUMNS;

    statusOptions = [
        { label: 'All', value: 'All' },
        { label: 'Draft', value: 'Draft' },
        { label: 'Pending Manager Approval', value: 'Pending Manager Approval' },
        { label: 'Approved', value: 'Approved' },
        { label: 'Rejected', value: 'Rejected' }
    ];

    @wire(getMyLeaveDashboard)
    wiredDashboard(result) {
        this.wiredDashboardResult = result;

        const { data, error } = result;

        if (data) {
            this.dashboard = data;
            this.error = undefined;
        } else if (error) {
            this.dashboard = undefined;
            this.error = error;
            console.error('Dashboard error:', error);
        }

        this.isLoading = false;
    }

    get errorMessage() {
        return this.error?.body?.message ||
            'Unable to load your leave dashboard.';
    }

    get casualBalance() {
        return this.dashboard?.leaveBalance?.Casual_Leave__c ?? 0;
    }

    get sickBalance() {
        return this.dashboard?.leaveBalance?.Sick_Leave__c ?? 0;
    }

    get annualBalance() {
        return this.dashboard?.leaveBalance?.Annual_Leave__c ?? 0;
    }

    get remainingBalance() {
        return this.dashboard?.leaveBalance?.Remaining_Leave__c ?? 0;
    }

    get hasLeaveRequests() {
        return this.filteredRequests.length > 0;
    }

    get filteredRequests() {
        const requests = this.dashboard?.leaveRequests || [];

        if (this.selectedStatus === 'All') {
            return requests;
        }

        return requests.filter(
            request => request.Status__c === this.selectedStatus
        );
    }

    handleStatusChange(event) {
        this.selectedStatus = event.detail.value;
    }

    async handleRefresh() {
        this.isLoading = true;

        try {
            await refreshApex(this.wiredDashboardResult);
        } finally {
            this.isLoading = false;
        }
    }
}
