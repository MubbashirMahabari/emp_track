
import { LightningElement, wire } from 'lwc';
import { refreshApex } from '@salesforce/apex';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';

import getMyLeaveDashboard from
    '@salesforce/apex/EmployeeLeaveHistoryController.getMyLeaveDashboard';

import submitLeaveRequest from
    '@salesforce/apex/EmployeeLeaveHistoryController.submitLeaveRequest';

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

    // Apply Leave form state
    isApplyLeaveModalOpen = false;
    isSubmitting = false;

    leaveType = '';
    fromDate = '';
    toDate = '';
    reason = '';

    leaveTypeOptions = [
        { label: 'Casual Leave', value: 'Casual Leave' },
        { label: 'Sick Leave', value: 'Sick Leave' },
        { label: 'Annual Leave', value: 'Annual Leave' }
    ];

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

    // Open Apply Leave modal
    openApplyLeaveModal() {
        this.isApplyLeaveModalOpen = true;
    }

    // Close Apply Leave modal
    closeApplyLeaveModal() {
        if (this.isSubmitting) {
            return;
        }

        this.isApplyLeaveModalOpen = false;
        this.resetForm();
    }

    // Form input handlers
    handleLeaveTypeChange(event) {
        this.leaveType = event.detail.value;
    }

    handleFromDateChange(event) {
        this.fromDate = event.target.value;
    }

    handleToDateChange(event) {
        this.toDate = event.target.value;
    }

    handleReasonChange(event) {
        this.reason = event.target.value;
    }

    // Submit leave request
    async handleSubmitLeave() {

        const inputs = [
            ...this.template.querySelectorAll(
                'lightning-combobox, lightning-input, lightning-textarea'
            )
        ].filter(input => input.name !== 'statusFilter');

        const allValid = inputs.reduce((validSoFar, input) => {
            input.reportValidity();
            return validSoFar && input.checkValidity();
        }, true);

        if (!allValid) {
            return;
        }

        if (this.fromDate > this.toDate) {
            this.showToast(
                'Invalid Dates',
                'From Date cannot be later than To Date.',
                'error'
            );
            return;
        }

        this.isSubmitting = true;

        try {
            await submitLeaveRequest({
                leaveType: this.leaveType,
                fromDate: this.fromDate,
                toDate: this.toDate,
                reason: this.reason
            });

            this.showToast(
                'Success',
                'Your leave request has been submitted successfully.',
                'success'
            );

            this.isApplyLeaveModalOpen = false;
            this.resetForm();

            this.selectedStatus = 'All';

            await refreshApex(this.wiredDashboardResult);

        } catch (error) {
            this.showToast(
                'Submission Failed',
                error?.body?.message ||
                    'Unable to submit your leave request.',
                'error'
            );
        } finally {
            this.isSubmitting = false;
        }
    }

    // Reset form values
    resetForm() {
        this.leaveType = '';
        this.fromDate = '';
        this.toDate = '';
        this.reason = '';
    }

    // Show toast notification
    showToast(title, message, variant) {
        this.dispatchEvent(
            new ShowToastEvent({
                title,
                message,
                variant
            })
        );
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
