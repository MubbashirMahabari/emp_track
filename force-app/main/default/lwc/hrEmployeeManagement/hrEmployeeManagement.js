import { LightningElement } from "lwc";
import { ShowToastEvent } from "lightning/platformShowToastEvent";

import getEmployees from "@salesforce/apex/HREmployeeController.getEmployees";

import getEmployeeOptions from "@salesforce/apex/HREmployeeController.getEmployeeOptions";

import getPicklistOptions from "@salesforce/apex/HREmployeeController.getPicklistOptions";

import createEmployee from "@salesforce/apex/HREmployeeController.createEmployee";

import updateEmployee from "@salesforce/apex/HREmployeeController.updateEmployee";

const COLUMNS = [
  {
    label: "Employee Name",
    fieldName: "Employee_Name__c"
  },
  {
    label: "Employee Code",
    fieldName: "Employee_Code__c"
  },
  {
    label: "Email",
    fieldName: "Employee_Email__c"
  },
  {
    label: "Department",
    fieldName: "Department__c"
  },
  {
    label: "Job Title",
    fieldName: "Job_Title__c"
  },
  {
    label: "Manager",
    fieldName: "ManagerName"
  },
  {
    label: "Status",
    fieldName: "Status__c"
  },
  {
    type: "action",
    typeAttributes: {
      rowActions: [{ label: "Edit", name: "edit" }]
    }
  }
];

const EMPTY_FORM = {
  Id: null,
  Employee_Name__c: "",
  Employee_Code__c: "",
  Employee_Email__c: "",
  Department__c: "",
  Job_Title__c: "",
  Joining_Date__c: null,
  Status__c: "Active",
  Manager__c: "",
  User__c: ""
};

export default class HrEmployeeManagement extends LightningElement {
  employees = [];
  columns = COLUMNS;

  searchKey = "";
  isLoading = false;
  isLoaded = false;
  isSaving = false;
  errorMessage = "";

  isModalOpen = false;
  isEditMode = false;

  form = { ...EMPTY_FORM };

  departmentOptions = [];
  statusOptions = [];

  userOptions = [{ label: "-- None --", value: "" }];

  connectedCallback() {
    this.initializeComponent();
  }

  get hasEmployees() {
    return this.employees.length > 0;
  }

  get modalTitle() {
    return this.isEditMode ? "Edit Employee" : "Add New Employee";
  }

  get saveButtonLabel() {
    return this.isEditMode ? "Update Employee" : "Create Employee";
  }

  async initializeComponent() {
    this.isLoading = true;

    try {
      const [users, picklists] = await Promise.all([
        getEmployeeOptions(),
        getPicklistOptions()
      ]);

      this.userOptions = [{ label: "-- None --", value: "" }, ...users];

      this.departmentOptions = [
        { label: "-- None --", value: "" },
        ...picklists.department
      ];

      this.statusOptions = picklists.status;

      await this.loadEmployees();
    } catch (error) {
      this.errorMessage = this.getErrorMessage(error);
    } finally {
      this.isLoading = false;
      this.isLoaded = true;
    }
  }

  async loadEmployees() {
    this.errorMessage = "";

    try {
      const data = await getEmployees({
        searchKey: this.searchKey
      });

      this.employees = data.map((employee) => ({
        ...employee,
        ManagerName: employee.Manager__r?.Name || "Not assigned"
      }));
    } catch (error) {
      this.employees = [];
      this.errorMessage = this.getErrorMessage(error);
    }
  }

  handleSearch(event) {
    this.searchKey = event.target.value;
    this.loadEmployees();
  }

  async handleRefresh() {
    this.isLoading = true;

    try {
      await this.loadEmployees();
    } finally {
      this.isLoading = false;
      this.isLoaded = true;
    }
  }

  openCreateModal() {
    this.isEditMode = false;
    this.form = { ...EMPTY_FORM };
    this.isModalOpen = true;
  }

  handleRowAction(event) {
    const actionName = event.detail.action.name;
    const employee = event.detail.row;

    if (actionName === "edit") {
      this.openEditModal(employee);
    }
  }

  openEditModal(employee) {
    this.isEditMode = true;

    this.form = {
      Id: employee.Id,
      Employee_Name__c: employee.Employee_Name__c || "",
      Employee_Code__c: employee.Employee_Code__c || "",
      Employee_Email__c: employee.Employee_Email__c || "",
      Department__c: employee.Department__c || "",
      Job_Title__c: employee.Job_Title__c || "",
      Joining_Date__c: employee.Joining_Date__c || null,
      Status__c: employee.Status__c || "Active",
      Manager__c: employee.Manager__c || "",
      User__c: employee.User__c || ""
    };

    this.isModalOpen = true;
  }

  handleFieldChange(event) {
    const field = event.target.name;
    this.form = {
      ...this.form,
      [this.getFieldApiName(field)]: event.detail?.value ?? event.target.value
    };
  }

  getFieldApiName(field) {
    const fieldMap = {
      employeeName: "Employee_Name__c",
      employeeCode: "Employee_Code__c",
      employeeEmail: "Employee_Email__c",
      department: "Department__c",
      jobTitle: "Job_Title__c",
      joiningDate: "Joining_Date__c",
      status: "Status__c",
      manager: "Manager__c",
      linkedUser: "User__c"
    };

    return fieldMap[field];
  }

  async handleSave() {
    const inputs = [
      ...this.template.querySelectorAll("lightning-input, lightning-combobox")
    ];

    const allValid = inputs.reduce((valid, input) => {
      input.reportValidity();
      return valid && input.checkValidity();
    }, true);

    if (!allValid) {
      return;
    }

    this.isSaving = true;

    const employee = {
      ...this.form,
      Manager__c: this.form.Manager__c || null,
      User__c: this.form.User__c || null
    };

    try {
      if (this.isEditMode) {
        await updateEmployee({ employee });

        this.showToast("Success", "Employee updated successfully.", "success");
      } else {
        await createEmployee({ employee });

        this.showToast("Success", "Employee created successfully.", "success");
      }

      this.isModalOpen = false;
      this.form = { ...EMPTY_FORM };

      await this.loadEmployees();
    } catch (error) {
      this.showToast("Error", this.getErrorMessage(error), "error");
    } finally {
      this.isSaving = false;
    }
  }

  closeModal() {
    if (this.isSaving) {
      return;
    }

    this.isModalOpen = false;
    this.form = { ...EMPTY_FORM };
  }

  getErrorMessage(error) {
    return (
      error?.body?.message ||
      error?.message ||
      "Something went wrong. Please try again."
    );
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
