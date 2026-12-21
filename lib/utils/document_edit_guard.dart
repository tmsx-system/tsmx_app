import 'erp_doc_utils.dart';

bool isEditableWorkflowState(String? workflowState) {
  final state = (workflowState ?? '').trim().toLowerCase();
  if (state.isEmpty || state == 'draft') return true;
  return state.contains('reject') ||
      state.contains('revisi') ||
      state.contains('revise');
}

bool canEditDraftDocument({
  required int docStatus,
  String? workflowState,
}) {
  return isDocDraft(docStatus) && isEditableWorkflowState(workflowState);
}

List<String> attachmentDisplayNames(List<Map<String, dynamic>> files) {
  return [
    for (final row in files)
      () {
        final fileName = row['file_name']?.toString().trim() ?? '';
        if (fileName.isNotEmpty) return fileName;
        return row['name']?.toString().trim() ?? '';
      }(),
  ].where((item) => item.isNotEmpty).toList();
}
