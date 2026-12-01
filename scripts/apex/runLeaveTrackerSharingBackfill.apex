Id batchJobId = Database.executeBatch(
    new LeaveTrackerSharingBackfillBatch(),
    1
);

System.debug('Leave Tracker Backfill Job ID: ' + batchJobId);