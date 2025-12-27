import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/widgets/app_header.dart';
import '../../../core/widgets/grid_background.dart';
import '../data/campaign_repository.dart';

// Wizard State Provider
final campaignWizardProvider =
    NotifierProvider<CampaignWizardNotifier, CampaignWizardState>(
      CampaignWizardNotifier.new,
    );

class CampaignWizardState {
  final int currentStep;
  final String name;
  final String type;
  final String? description;
  final DateTime? startDate;
  final DateTime? endDate;
  final String? selectedTemplate;
  final List<String> selectedObjectives;
  final List<Map<String, dynamic>> generatedTasks;
  final List<String> assignedEmployees;
  final bool sendNotification;

  CampaignWizardState({
    this.currentStep = 0,
    this.name = '',
    this.type = 'field_marketing',
    this.description,
    this.startDate,
    this.endDate,
    this.selectedTemplate,
    this.selectedObjectives = const [],
    this.generatedTasks = const [],
    this.assignedEmployees = const [],
    this.sendNotification = true,
  });

  CampaignWizardState copyWith({
    int? currentStep,
    String? name,
    String? type,
    String? description,
    DateTime? startDate,
    DateTime? endDate,
    String? selectedTemplate,
    List<String>? selectedObjectives,
    List<Map<String, dynamic>>? generatedTasks,
    List<String>? assignedEmployees,
    bool? sendNotification,
  }) {
    return CampaignWizardState(
      currentStep: currentStep ?? this.currentStep,
      name: name ?? this.name,
      type: type ?? this.type,
      description: description ?? this.description,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      selectedTemplate: selectedTemplate ?? this.selectedTemplate,
      selectedObjectives: selectedObjectives ?? this.selectedObjectives,
      generatedTasks: generatedTasks ?? this.generatedTasks,
      assignedEmployees: assignedEmployees ?? this.assignedEmployees,
      sendNotification: sendNotification ?? this.sendNotification,
    );
  }
}

class CampaignWizardNotifier extends Notifier<CampaignWizardState> {
  @override
  CampaignWizardState build() {
    return CampaignWizardState();
  }

  void nextStep() {
    if (state.currentStep < 4) {
      // If moving to Task Review (Step 2 -> 3), generate mock tasks
      if (state.currentStep == 1) {
        _generateMockTasks();
      }
      state = state.copyWith(currentStep: state.currentStep + 1);
    }
  }

  void previousStep() {
    if (state.currentStep > 0) {
      state = state.copyWith(currentStep: state.currentStep - 1);
    }
  }

  void updateBasicInfo({
    String? name,
    String? type,
    String? description,
    DateTime? startDate,
    DateTime? endDate,
  }) {
    state = state.copyWith(
      name: name,
      type: type,
      description: description,
      startDate: startDate,
      endDate: endDate,
    );
  }

  void selectTemplate(String templateId) {
    state = state.copyWith(selectedTemplate: templateId);
    // Auto-select objectives based on template (Mock logic)
    if (templateId == 'new_region') {
      state = state.copyWith(
        selectedObjectives: [
          'discover_new_clients',
          'distribute_flyers',
          'measure_signage',
        ],
      );
    }
  }

  void toggleObjective(String objectiveId) {
    final current = List<String>.from(state.selectedObjectives);
    if (current.contains(objectiveId)) {
      current.remove(objectiveId);
    } else {
      current.add(objectiveId);
    }
    state = state.copyWith(selectedObjectives: current);
  }

  void _generateMockTasks() {
    // Mock task generation based on objectives
    final tasks = <Map<String, dynamic>>[];

    if (state.selectedObjectives.contains('discover_new_clients')) {
      tasks.add({
        'title': 'زيارة متجر جديد',
        'description': 'البحث عن عملاء جدد في المنطقة المستهدفة',
        'checkpoints': [
          {'title': 'تسجيل بيانات العميل', 'isChecked': false},
          {'title': 'التقاط صورة للمحل', 'isChecked': false},
          {'title': 'تأكيد الزيارة', 'isChecked': false},
        ],
      });
    }

    if (state.selectedObjectives.contains('distribute_flyers')) {
      tasks.add({
        'title': 'توزيع دعايات',
        'description': 'توزيع بروشورات المنتج الجديد (500 نسخة)',
        'checkpoints': [
          {'title': 'استلام المواد الدعائية', 'isChecked': false},
          {'title': 'توزيع في الشارع الرئيسي', 'isChecked': false},
          {'title': 'توثيق التوزيع بالصور', 'isChecked': false},
        ],
      });
    }

    if (state.selectedObjectives.contains('measure_signage')) {
      tasks.add({
        'title': 'أخذ قياسات لوحات',
        'description': 'أخذ قياسات للمحلات المؤهلة لتركيب لوحات',
        'checkpoints': [
          {'title': 'أخذ الطول والعرض', 'isChecked': false},
          {'title': 'تصوير الواجهة', 'isChecked': false},
          {'title': 'طلب موافقة العميل', 'isChecked': false},
        ],
      });
    }

    state = state.copyWith(generatedTasks: tasks);
  }

  void toggleEmployee(String employeeId) {
    final current = List<String>.from(state.assignedEmployees);
    if (current.contains(employeeId)) {
      current.remove(employeeId);
    } else {
      current.add(employeeId);
    }
    state = state.copyWith(assignedEmployees: current);
  }

  void setNotification(bool value) {
    state = state.copyWith(sendNotification: value);
  }
}

class CampaignWizardScreen extends ConsumerWidget {
  const CampaignWizardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wizardState = ref.watch(campaignWizardProvider);
    final notifier = ref.read(campaignWizardProvider.notifier);

    return Scaffold(
      backgroundColor: AppColors.lightGridBackground,
      body: GridBackground(
        child: Column(
          children: [
            const AppHeader(title: 'معالج إنشاء الحملة', showBackButton: true),
            // Stepper Indicator
            _buildStepper(wizardState.currentStep),

            Expanded(
              child: PageView(
                physics: const NeverScrollableScrollPhysics(),
                controller: PageController(
                  initialPage: wizardState.currentStep,
                ),
                children: [
                  // We only show the current step's widget
                  if (wizardState.currentStep == 0)
                    _Step1BasicInfo(notifier: notifier, state: wizardState),
                  if (wizardState.currentStep == 1)
                    _Step2Objectives(notifier: notifier, state: wizardState),
                  if (wizardState.currentStep == 2)
                    _Step3TaskReview(notifier: notifier, state: wizardState),
                  if (wizardState.currentStep == 3)
                    _Step4Assignment(notifier: notifier, state: wizardState),
                  if (wizardState.currentStep == 4)
                    _Step5Summary(notifier: notifier, state: wizardState),
                ],
              ),
            ),

            // Bottom Navigation
            _buildBottomBar(context, ref, wizardState, notifier),
          ],
        ),
      ),
    );
  }

  Widget _buildStepper(int currentStep) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
      color: Colors.white.withOpacity(0.5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: List.generate(5, (index) {
          final isActive = index <= currentStep;
          final isCurrent = index == currentStep;
          return Expanded(
            child: Row(
              children: [
                Expanded(
                  child: Divider(
                    color: index == 0
                        ? Colors.transparent
                        : (isActive
                              ? AppColors.jabaliBlue
                              : Colors.grey.shade300),
                    thickness: 2,
                  ),
                ),
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isActive
                        ? AppColors.jabaliBlue
                        : Colors.grey.shade200,
                    border: isCurrent
                        ? Border.all(color: AppColors.jabaliGold, width: 2)
                        : null,
                    boxShadow: isActive
                        ? [
                            BoxShadow(
                              color: AppColors.jabaliBlue.withOpacity(0.3),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ]
                        : null,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    '${index + 1}',
                    style: TextStyle(
                      color: isActive ? Colors.white : Colors.grey.shade600,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Expanded(
                  child: Divider(
                    color: index == 4
                        ? Colors.transparent
                        : (index < currentStep
                              ? AppColors.jabaliBlue
                              : Colors.grey.shade300),
                    thickness: 2,
                  ),
                ),
              ],
            ),
          );
        }),
      ),
    );
  }

  Widget _buildBottomBar(
    BuildContext context,
    WidgetRef ref,
    CampaignWizardState state,
    CampaignWizardNotifier notifier,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Row(
        children: [
          if (state.currentStep > 0)
            Expanded(
              child: OutlinedButton(
                onPressed: notifier.previousStep,
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  side: const BorderSide(color: AppColors.jabaliBlue),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'السابق',
                  style: TextStyle(
                    color: AppColors.jabaliBlue,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          if (state.currentStep > 0) const SizedBox(width: 16),
          Expanded(
            flex: 2,
            child: ElevatedButton(
              onPressed: () async {
                if (state.currentStep == 4) {
                  // Publish Logic
                  await _publishCampaign(context, ref, state);
                } else {
                  notifier.nextStep();
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.jabaliBlue,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                elevation: 4,
              ),
              child: Text(
                state.currentStep == 4 ? 'حفظ ونشر الحملة 🚀' : 'التالي',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _publishCampaign(
    BuildContext context,
    WidgetRef ref,
    CampaignWizardState state,
  ) async {
    // Show loading
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(child: CircularProgressIndicator()),
    );

    try {
      final campaignData = {
        'name': state.name,
        'description': state.description,
        'type': state.type,
        'start_date': DateFormat('yyyy-MM-dd').format(state.startDate!),
        'end_date': DateFormat('yyyy-MM-dd').format(state.endDate!),
        'status': 'active',
        // In a real app, we would send objectives, tasks, and assignments here too
      };

      await ref.read(campaignRepositoryProvider).createCampaign(campaignData);

      if (context.mounted) {
        Navigator.pop(context); // Hide loading
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تم نشر الحملة بنجاح!'),
            backgroundColor: Colors.green,
          ),
        );
        context.pop(); // Exit wizard
      }
    } catch (e) {
      if (context.mounted) {
        Navigator.pop(context); // Hide loading
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('حدث خطأ: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }
}

// --- Steps Widgets ---

class _Step1BasicInfo extends StatefulWidget {
  final CampaignWizardNotifier notifier;
  final CampaignWizardState state;

  const _Step1BasicInfo({required this.notifier, required this.state});

  @override
  State<_Step1BasicInfo> createState() => _Step1BasicInfoState();
}

class _Step1BasicInfoState extends State<_Step1BasicInfo> {
  late TextEditingController _nameController;
  late TextEditingController _descController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.state.name);
    _descController = TextEditingController(text: widget.state.description);

    _nameController.addListener(
      () => widget.notifier.updateBasicInfo(name: _nameController.text),
    );
    _descController.addListener(
      () => widget.notifier.updateBasicInfo(description: _descController.text),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'المعلومات الأساسية',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          const Text(
            'أدخل تفاصيل الحملة للبدء',
            style: TextStyle(color: Colors.grey),
          ),
          const SizedBox(height: 24),

          _buildTextField(
            controller: _nameController,
            label: 'اسم الحملة',
            icon: Icons.campaign,
          ),
          const SizedBox(height: 16),

          // Campaign Types
          SizedBox(
            height: 110,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                _buildTypeCard('field_marketing', 'تسويق ميداني', '🏃'),
                _buildTypeCard('telemarketing', 'تسويق هاتفي', '📞'),
                _buildTypeCard('digital_marketing', 'تسويق إلكتروني', '💻'),
              ],
            ),
          ),
          const SizedBox(height: 16),

          Row(
            children: [
              Expanded(child: _buildDatePicker(context, true)),
              const SizedBox(width: 12),
              Expanded(child: _buildDatePicker(context, false)),
            ],
          ),
          const SizedBox(height: 16),

          _buildTextField(
            controller: _descController,
            label: 'وصف مختصر (اختياري)',
            icon: Icons.description,
            maxLines: 3,
          ),
        ],
      ),
    );
  }

  Widget _buildTypeCard(String value, String label, String icon) {
    final isSelected = widget.state.type == value;
    return GestureDetector(
      onTap: () => widget.notifier.updateBasicInfo(type: value),
      child: Container(
        width: 110,
        margin: const EdgeInsets.only(left: 12),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.jabaliBlue : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? AppColors.jabaliBlue : Colors.grey.shade200,
            width: 2,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(icon, style: const TextStyle(fontSize: 24)),
            const SizedBox(height: 8),
            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: isSelected ? Colors.white : AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    int maxLines = 1,
  }) {
    return TextField(
      controller: controller,
      maxLines: maxLines,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: AppColors.jabaliBlue),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        filled: true,
        fillColor: Colors.white,
      ),
    );
  }

  Widget _buildDatePicker(BuildContext context, bool isStart) {
    final date = isStart ? widget.state.startDate : widget.state.endDate;
    return GestureDetector(
      onTap: () async {
        final picked = await showDatePicker(
          context: context,
          initialDate: DateTime.now(),
          firstDate: DateTime.now(),
          lastDate: DateTime(2030),
        );
        if (picked != null) {
          if (isStart)
            widget.notifier.updateBasicInfo(startDate: picked);
          else
            widget.notifier.updateBasicInfo(endDate: picked);
        }
      },
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey.shade300),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.calendar_today,
              size: 18,
              color: AppColors.jabaliBlue,
            ),
            const SizedBox(width: 8),
            Text(
              date != null
                  ? DateFormat('yyyy-MM-dd').format(date)
                  : (isStart ? 'البداية' : 'النهاية'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Step2Objectives extends StatelessWidget {
  final CampaignWizardNotifier notifier;
  final CampaignWizardState state;

  const _Step2Objectives({required this.notifier, required this.state});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'الأهداف والقوالب',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          const Text(
            'اختر قالبًا لتوليد المهام تلقائيًا',
            style: TextStyle(color: Colors.grey),
          ),
          const SizedBox(height: 24),

          const Text(
            'القوالب الجاهزة',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          _buildTemplateCard(
            'new_region',
            'حملة استهداف مناطق جديدة',
            'اكتشاف عملاء، توزيع دعايات، مسح ميداني',
          ),
          _buildTemplateCard(
            'product_launch',
            'ترويج منتج جديد',
            'زيارة عملاء حاليين، توزيع عينات، جمع آراء',
          ),

          const SizedBox(height: 24),
          if (state.selectedTemplate != null) ...[
            const Text(
              'الأهداف المحددة',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            _buildObjectiveTile('discover_new_clients', 'اكتشاف عملاء جدد'),
            _buildObjectiveTile('distribute_flyers', 'توزيع دعايات'),
            _buildObjectiveTile('measure_signage', 'أخذ قياسات لوحات'),
          ],
        ],
      ),
    );
  }

  Widget _buildTemplateCard(String id, String title, String subtitle) {
    final isSelected = state.selectedTemplate == id;
    return GestureDetector(
      onTap: () => notifier.selectTemplate(id),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.jabaliBlue.withOpacity(0.1)
              : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? AppColors.jabaliBlue : Colors.grey.shade200,
            width: 2,
          ),
        ),
        child: Row(
          children: [
            Icon(
              isSelected ? Icons.check_circle : Icons.circle_outlined,
              color: isSelected ? AppColors.jabaliBlue : Colors.grey,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: const TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildObjectiveTile(String id, String title) {
    final isSelected = state.selectedObjectives.contains(id);
    return CheckboxListTile(
      value: isSelected,
      onChanged: (v) => notifier.toggleObjective(id),
      title: Text(title),
      activeColor: AppColors.jabaliBlue,
      contentPadding: EdgeInsets.zero,
      controlAffinity: ListTileControlAffinity.leading,
    );
  }
}

class _Step3TaskReview extends StatelessWidget {
  final CampaignWizardNotifier notifier;
  final CampaignWizardState state;

  const _Step3TaskReview({required this.notifier, required this.state});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'مراجعة المهام',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          const Text(
            'تم توليد هذه المهام بناءً على الأهداف المختارة',
            style: TextStyle(color: Colors.grey),
          ),
          const SizedBox(height: 24),

          ...state.generatedTasks.map((task) => _buildTaskCard(task)),

          Center(
            child: TextButton.icon(
              onPressed: () {},
              icon: const Icon(Icons.add),
              label: const Text('إضافة مهمة يدوياً'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTaskCard(Map<String, dynamic> task) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ExpansionTile(
        title: Text(
          task['title'],
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text(
          task['description'],
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: (task['checkpoints'] as List).map<Widget>((cp) {
                return Row(
                  children: [
                    const Icon(Icons.check_box_outline_blank, size: 20),
                    const SizedBox(width: 8),
                    Text(cp['title']),
                  ],
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}

class _Step4Assignment extends StatelessWidget {
  final CampaignWizardNotifier notifier;
  final CampaignWizardState state;

  const _Step4Assignment({required this.notifier, required this.state});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'التعيين والجدولة',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          const Text(
            'اختر الموظفين أو الفرق لتنفيذ الحملة',
            style: TextStyle(color: Colors.grey),
          ),
          const SizedBox(height: 24),

          const Text(
            'الموظفين المتاحين',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          _buildEmployeeTile('emp1', 'أحمد محمد', 'مشرف منطقة'),
          _buildEmployeeTile('emp2', 'سارة علي', 'مسوق ميداني'),
          _buildEmployeeTile('emp3', 'خالد عمر', 'مسوق ميداني'),

          const SizedBox(height: 24),
          SwitchListTile(
            value: state.sendNotification,
            onChanged: (v) => notifier.setNotification(v),
            title: const Text('إرسال إشعارات للموظفين'),
            subtitle: const Text('سيتم تنبيه الموظفين عند نشر الحملة'),
            activeColor: AppColors.jabaliBlue,
          ),
        ],
      ),
    );
  }

  Widget _buildEmployeeTile(String id, String name, String role) {
    final isSelected = state.assignedEmployees.contains(id);
    return CheckboxListTile(
      value: isSelected,
      onChanged: (v) => notifier.toggleEmployee(id),
      title: Text(name),
      subtitle: Text(role),
      secondary: CircleAvatar(
        backgroundColor: Colors.grey.shade200,
        child: Text(name[0]),
      ),
      activeColor: AppColors.jabaliBlue,
    );
  }
}

class _Step5Summary extends StatelessWidget {
  final CampaignWizardNotifier notifier;
  final CampaignWizardState state;

  const _Step5Summary({required this.notifier, required this.state});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'ملخص الحملة',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          const Text(
            'راجع التفاصيل قبل النشر النهائي',
            style: TextStyle(color: Colors.grey),
          ),
          const SizedBox(height: 24),

          _buildSummaryCard(
            title: 'المعلومات الأساسية',
            children: [
              _buildSummaryRow('الاسم', state.name),
              _buildSummaryRow('النوع', state.type),
              _buildSummaryRow(
                'التاريخ',
                '${DateFormat('yyyy-MM-dd').format(state.startDate!)} - ${DateFormat('yyyy-MM-dd').format(state.endDate!)}',
              ),
            ],
          ),
          const SizedBox(height: 16),

          _buildSummaryCard(
            title: 'المهام والأهداف',
            children: [
              _buildSummaryRow(
                'الأهداف',
                '${state.selectedObjectives.length} أهداف محددة',
              ),
              _buildSummaryRow(
                'المهام المولدة',
                '${state.generatedTasks.length} مهام',
              ),
            ],
          ),
          const SizedBox(height: 16),

          _buildSummaryCard(
            title: 'التعيين',
            children: [
              _buildSummaryRow(
                'الموظفين',
                '${state.assignedEmployees.length} موظفين',
              ),
              _buildSummaryRow(
                'الإشعارات',
                state.sendNotification ? 'مفعلة' : 'معطلة',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryCard({
    required String title,
    required List<Widget> children,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              color: AppColors.jabaliBlue,
            ),
          ),
          const Divider(height: 24),
          ...children,
        ],
      ),
    );
  }

  Widget _buildSummaryRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: Colors.grey)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}
