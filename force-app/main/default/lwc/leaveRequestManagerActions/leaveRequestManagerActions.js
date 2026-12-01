import { LightningElement, api } from "lwc";

import approveLeaveRequest from "@salesforce/apex/LeaveApprovalService.approveLeaveRequest";

import rejectLeaveRequest from "@salesforce/apex/LeaveApprovalService.rejectLeaveRequest";

import { ShowToastEvent } from "lightning/platformShowToastEvent";
import { CloseActionScreenEvent } from "lightning/actions";
import { notifyRecordUpdateAvailable } from "lightning/uiRecordApi";

export default class LeaveRequestManagerActions extends LightningElement {
  @api recordId;

  isLoading = false;
  isRejecting = false;
  managerComment = "";

  handleShowReject() {
    this.isRejecting = true;
  }

  handleBack() {
    this.isRejecting = false;
    this.managerComment = "";
  }

  handleCommentChange(event) {
    this.managerComment = event.target.value;
  }

  handleCancel() {
    this.dispatchEvent(new CloseActionScreenEvent());
  }

  async handleApprove() {
    this.isLoading = true;

    try {
      await approveLeaveRequest({
        leaveRequestId: this.recordId
      });

      this.showToast(
        "Success",
        "Leave request approved successfully.",
        "success"
      );

      await notifyRecordUpdateAvailable([{ recordId: this.recordId }]);

      this.dispatchEvent(new CloseActionScreenEvent());
    } catch (error) {
      this.showToast(
        "Approval Failed",
        error.body?.message || "Unable to approve leave request.",
        "error"
      );
    } finally {
      this.isLoading = false;
    }
  }

  async handleReject() {
    if (!this.managerComment.trim()) {
      this.showToast(
        "Validation Error",
        "Manager comment is required.",
        "warning"
      );
      return;
    }

    this.isLoading = true;

    try {
      await rejectLeaveRequest({
        leaveRequestId: this.recordId,
        managerComment: this.managerComment
      });

      this.showToast(
        "Success",
        "Leave request rejected successfully.",
        "success"
      );

      await notifyRecordUpdateAvailable([{ recordId: this.recordId }]);

      this.dispatchEvent(new CloseActionScreenEvent());
    } catch (error) {
      this.showToast(
        "Rejection Failed",
        error.body?.message || "Unable to reject leave request.",
        "error"
      );
    } finally {
      this.isLoading = false;
    }
  }

  showToast(title, message, variant) {
    this.dispatchEvent(
      new ShowToastEvent({
        title,
        message,
        variant
      })
    );
  }
}
