import 'package:flutter/material.dart';
import 'dart:async';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:drift/drift.dart' as drift;
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/yemen_locations.dart';
import '../../../core/database/app_database.dart';
import '../../../core/providers/clients_provider.dart';
import '../../../core/providers/database_provider.dart';
import '../../clients/presentation/client_employee_form_dialog.dart';

class CustomerFormScreen extends ConsumerStatefulWidget {
  final String clientType;
  final ClientsCompanion? clientToEdit; // Added for editing
  final int? clientId; // Added for editing

  const CustomerFormScreen({
    super.key,
    this.clientType = 'client',
    this.clientToEdit,
    this.clientId,
  });

  @override
  ConsumerState<CustomerFormScreen> createState() => _CustomerFormScreenState();
}

class _CustomerFormScreenState extends ConsumerState<CustomerFormScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _formKey = GlobalKey<FormState>();
  static Map<String, String?> _lastSelectedLocation = {
    'province': null,
    'district': null,
  };

  // Controllers
  late final TextEditingController _nameController;
  late final TextEditingController _emailController;
  late final TextEditingController _addressController;
  late final TextEditingController _notesController;
  final TextEditingController _customProvinceController =
      TextEditingController();
  final TextEditingController _customDistrictController =
      TextEditingController();

  // New Controllers - Shop Info
  late final TextEditingController _shopNameController;
  late final TextEditingController _ownerNameController;
  late final TextEditingController _technicianCountController;

  // New Controllers - Relationship
  late final TextEditingController _biasCompanyNameController;

  // New Controllers - Suppliers
  late final TextEditingController _mainSupplierNameController;

  // New Controllers - Sales
  late final TextEditingController _bestSellingItemAljabaliController;
  late final TextEditingController _bestSellingItemCompetitorsController;
  late final TextEditingController _quantitySoldController;

  // New Controllers - Feedback
  late final TextEditingController _positiveFeedbackController;
  late final TextEditingController _negativeFeedbackController;
  late final TextEditingController _consumerComplaintsController;

  // New Controllers - Suggestions
  late final TextEditingController _suggestionsNewPartsController;
  late final TextEditingController _suggestionsMetersController;
  late final TextEditingController _suggestionsUnavailableController;
  late final TextEditingController _suggestionsImprovementController;

  // New Controllers - Engineers
  late final TextEditingController _workshopTypeController;
  late final TextEditingController _mostRequestedPartsController;
  late final TextEditingController _technicalNotesController;

  // New Controllers - Oil Traders
  late final TextEditingController _oilSalesIncreaseRequirementsController;
  late final TextEditingController _opinionAljabaliOilsController;
  late final TextEditingController _opinionCompetitorOilsController;

  // New Phone Lists
  final List<TextEditingController> _shopPhoneControllers = [];
  final List<TextEditingController> _ownerPhoneControllers = [];
  final List<TextEditingController> _installedSparePartsControllers = [];

  // Phone numbers list
  final List<TextEditingController> _phoneControllers = [];

  // Dropdowns
  String? _selectedType;
  String? _selectedProvince;
  String? _selectedDistrict;
  String? _selectedImportance;
  String? _selectedLoyaltyLevel;
  bool _isAgent = false;

  // New State Variables
  String? _selectedShopSize;
  String? _selectedCooperationLevel;
  bool _hasBias = false;
  int? _supplierSatisfactionRating;
  String? _selectedCompetitorGoodsAvailability;
  String? _selectedAljabaliGoodsAvailability;

  // Specific Data State
  bool _hasFlangeOils = false;
  String? _selectedMostUsedOilType;
  String? _selectedOilUsageReason;

  // GPS and Images
  String? _gpsLocation;
  bool _isLoadingLocation = false;
  DateTime? _lastVisit;
  final List<String> _imagePaths = [];
  final List<String> _insideImagePaths = [];
  final List<String> _outsideImagePaths = [];
  String? _profileImagePath; // Added for profile image
  final ImagePicker _imagePicker = ImagePicker();

  final List<String> _customerTypes = [
    'معرض مترات / تاجر دراجات نارية',
    'تاجر قطع غيار',
    'بنشر / تاجر زيوت',
    'تاجر جملة',
    'تاجر تجزئة',
    'تاجر جملة وتجزئة',
    'ورشة / ميكانيكي',
  ];

  final List<String> _importanceLevels = ['A', 'B', 'C'];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);

    // Initialize with existing data if editing
    final client = widget.clientToEdit;

    _nameController = TextEditingController(text: client?.name.value);
    _emailController = TextEditingController(text: client?.email.value);
    _addressController = TextEditingController(text: client?.address.value);
    _notesController = TextEditingController(text: client?.notes.value);

    _selectedType = client?.category.value;

    // Sticky Location Logic
    if (client != null) {
      _selectedProvince = client.province.value;
      _selectedDistrict = client.district.value;
    } else {
      // Load last selected location for new clients
      _selectedProvince = _lastSelectedLocation['province'];
      _selectedDistrict = _lastSelectedLocation['district'];
    }

    _selectedImportance = client?.importance.value;
    _selectedLoyaltyLevel = client?.loyaltyLevel.value;
    _isAgent = client?.isAgent.value ?? (widget.clientType == 'agent');
    _gpsLocation = client?.gpsLocation.value;
    _lastVisit = client?.lastVisit.value ?? DateTime.now();
    _profileImagePath = client?.profileImage.value; // Load profile image

    // Auto-capture location for new clients if not set
    if (_gpsLocation == null) {
      _getCurrentLocation();
    }

    // Initialize phone controllers
    if (client != null && client.phone.value != null) {
      for (final phone in client.phone.value!) {
        _phoneControllers.add(
          TextEditingController(text: _sanitizePhoneNumber(phone)),
        );
      }
    } else {
      _phoneControllers.add(TextEditingController());
    }

    // Initialize images
    if (client != null && client.images.value != null) {
      _imagePaths.addAll(client.images.value!);
    }
    if (client != null && client.imagesInside.value != null) {
      _insideImagePaths.addAll(client.imagesInside.value!);
    }
    if (client != null && client.imagesOutside.value != null) {
      _outsideImagePaths.addAll(client.imagesOutside.value!);
    }

    // Initialize New Controllers
    _shopNameController = TextEditingController(text: client?.shopName.value);
    _ownerNameController = TextEditingController(text: client?.ownerName.value);
    _technicianCountController = TextEditingController(
      text: client?.technicianCount.value?.toString(),
    );
    _biasCompanyNameController = TextEditingController(
      text: client?.biasCompanyName.value,
    );
    _mainSupplierNameController = TextEditingController(
      text: client?.mainSupplierName.value,
    );
    _bestSellingItemAljabaliController = TextEditingController(
      text: client?.bestSellingItemAljabali.value,
    );
    _bestSellingItemCompetitorsController = TextEditingController(
      text: client?.bestSellingItemCompetitors.value,
    );
    _quantitySoldController = TextEditingController(
      text: client?.quantitySold.value?.toString(),
    );
    _positiveFeedbackController = TextEditingController(
      text: client?.positiveFeedback.value,
    );
    _negativeFeedbackController = TextEditingController(
      text: client?.negativeFeedback.value,
    );
    _consumerComplaintsController = TextEditingController(
      text: client?.consumerComplaints.value,
    );
    _suggestionsNewPartsController = TextEditingController(
      text: client?.suggestionsNewParts.value,
    );
    _suggestionsMetersController = TextEditingController(
      text: client?.suggestionsMeters.value,
    );
    _suggestionsUnavailableController = TextEditingController(
      text: client?.suggestionsUnavailable.value,
    );
    _suggestionsImprovementController = TextEditingController(
      text: client?.suggestionsImprovement.value,
    );
    _workshopTypeController = TextEditingController(
      text: client?.workshopType.value,
    );
    _mostRequestedPartsController = TextEditingController(
      text: client?.mostRequestedParts.value,
    );
    _technicalNotesController = TextEditingController(
      text: client?.technicalNotes.value,
    );
    _oilSalesIncreaseRequirementsController = TextEditingController(
      text: client?.oilSalesIncreaseRequirements.value,
    );
    _opinionAljabaliOilsController = TextEditingController(
      text: client?.opinionAljabaliOils.value,
    );
    _opinionCompetitorOilsController = TextEditingController(
      text: client?.opinionCompetitorOils.value,
    );

    // Initialize State Variables
    _selectedShopSize = client?.shopSize.value;
    _selectedCooperationLevel = client?.cooperationLevel.value;
    _hasBias = client?.hasBias.value ?? false;
    _supplierSatisfactionRating = client?.supplierSatisfactionRating.value;
    _selectedCompetitorGoodsAvailability =
        client?.competitorGoodsAvailability.value;
    _selectedAljabaliGoodsAvailability =
        client?.aljabaliGoodsAvailability.value;
    _hasFlangeOils = client?.hasFlangeOils.value ?? false;
    _selectedMostUsedOilType = client?.mostUsedOilType.value;
    _selectedOilUsageReason = client?.oilUsageReason.value;

    // Initialize Phone Lists
    if (client != null && client.shopPhones.value != null) {
      for (final phone in client.shopPhones.value!) {
        _shopPhoneControllers.add(
          TextEditingController(text: _sanitizePhoneNumber(phone)),
        );
      }
    } else {
      _shopPhoneControllers.add(TextEditingController());
    }

    if (client != null && client.ownerPhones.value != null) {
      for (final phone in client.ownerPhones.value!) {
        _ownerPhoneControllers.add(
          TextEditingController(text: _sanitizePhoneNumber(phone)),
        );
      }
    } else {
      _ownerPhoneControllers.add(TextEditingController());
    }

    if (client != null && client.installedSparePartsTypes.value != null) {
      for (final part in client.installedSparePartsTypes.value!) {
        _installedSparePartsControllers.add(TextEditingController(text: part));
      }
    } else {
      _installedSparePartsControllers.add(TextEditingController());
    }
  }

  String _sanitizePhoneNumber(String phone) {
    // Remove brackets, quotes, and backslashes
    return phone.replaceAll(RegExp(r'[\\\[\]"]'), '').trim();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _nameController.dispose();
    _addressController.dispose();
    _notesController.dispose();
    _customProvinceController.dispose();
    _customDistrictController.dispose();
    for (var controller in _phoneControllers) {
      controller.dispose();
    }
    // Dispose New Controllers
    _shopNameController.dispose();
    _ownerNameController.dispose();
    _technicianCountController.dispose();
    _biasCompanyNameController.dispose();
    _mainSupplierNameController.dispose();
    _bestSellingItemAljabaliController.dispose();
    _bestSellingItemCompetitorsController.dispose();
    _quantitySoldController.dispose();
    _positiveFeedbackController.dispose();
    _negativeFeedbackController.dispose();
    _consumerComplaintsController.dispose();
    _suggestionsNewPartsController.dispose();
    _suggestionsMetersController.dispose();
    _suggestionsUnavailableController.dispose();
    _suggestionsImprovementController.dispose();
    _workshopTypeController.dispose();
    _mostRequestedPartsController.dispose();
    _technicalNotesController.dispose();
    _oilSalesIncreaseRequirementsController.dispose();
    _opinionAljabaliOilsController.dispose();
    _opinionCompetitorOilsController.dispose();

    for (var c in _shopPhoneControllers) c.dispose();
    for (var c in _ownerPhoneControllers) c.dispose();
    for (var c in _installedSparePartsControllers) c.dispose();

    super.dispose();
  }

  Future<void> _pickProfileImage() async {
    try {
      final XFile? photo = await _imagePicker.pickImage(
        source: ImageSource.gallery, // Or show dialog for camera/gallery
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );

      if (photo != null) {
        setState(() {
          _profileImagePath = photo.path;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('خطأ في اختيار الصورة: $e')));
      }
    }
  }

  void _addPhoneField() {
    if (_phoneControllers.length < 3) {
      setState(() {
        _phoneControllers.add(TextEditingController());
      });
    }
  }

  void _removePhoneField(int index) {
    if (_phoneControllers.length > 1) {
      setState(() {
        _phoneControllers[index].dispose();
        _phoneControllers.removeAt(index);
      });
    }
  }

  void _addDynamicPhoneField(List<TextEditingController> controllers) {
    if (controllers.length < 3) {
      setState(() {
        controllers.add(TextEditingController());
      });
    }
  }

  List<Widget> _buildDynamicPhoneFields(
    List<TextEditingController> controllers,
    String labelPrefix,
  ) {
    return List.generate(controllers.length, (index) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(
          children: [
            Expanded(
              child: TextFormField(
                controller: controllers[index],
                keyboardType: TextInputType.phone,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(9),
                ],
                decoration: InputDecoration(
                  labelText: '$labelPrefix ${index + 1}',
                  hintText: '777123456',
                  prefixIcon: const Icon(Icons.phone),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  filled: true,
                  fillColor: Colors.white,
                ),
                validator: (value) {
                  if (value != null && value.isNotEmpty) {
                    if (value.length < 6 || value.length > 9) {
                      return 'رقم الهاتف يجب أن يكون بين 6 و 9 أرقام';
                    }
                  }
                  return null;
                },
              ),
            ),
            if (controllers.length > 1)
              IconButton(
                icon: const Icon(
                  Icons.remove_circle_outline,
                  color: Colors.red,
                ),
                onPressed: () {
                  setState(() {
                    controllers[index].dispose();
                    controllers.removeAt(index);
                  });
                },
              ),
          ],
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final citiesAsync = ref.watch(watchCitiesProvider);
    final classificationsAsync = ref.watch(watchClassificationsProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('إضافة عميل جديد'),
        elevation: 0,
        bottom: TabBar(
          controller: _tabController,
          labelColor: AppColors.jabaliBlue,
          unselectedLabelColor: const Color.fromARGB(
            255,
            0,
            0,
            0,
          ), // A slightly faded version of the brand color
          indicatorColor:
              AppColors.jabaliBlue, // The main brand color for the indicator
          tabs: const [
            Tab(text: 'البيانات الأساسية'),
            Tab(text: 'التعاون والمبيعات'),
            Tab(text: 'آراء ومقترحات'),
            Tab(text: 'بيانات فنية'),
            Tab(text: 'التقييم والملاحظات'),
          ],
          isScrollable: true, // Make tabs scrollable to fit
        ),
      ),

      body: Form(
        key: _formKey,
        child: Column(
          children: [
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _buildBasicInfoTab(citiesAsync, classificationsAsync),
                  _buildCooperationAndSalesTab(),
                  _buildFeedbackAndSuggestionsTab(),
                  _buildSpecificDataTab(),
                  _buildEvaluationAndNotesTab(),
                ],
              ),
            ),
            _buildBottomButtons(),
          ],
        ),
      ),
    );
  }

  Widget _buildBasicInfoTab(
    AsyncValue<List<City>> citiesAsync,
    AsyncValue<List<Classification>> classificationsAsync,
  ) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Profile Image Section
          Center(
            child: Stack(
              children: [
                GestureDetector(
                  onTap: _pickProfileImage,
                  child: Container(
                    width: 100,
                    height: 100,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.grey.shade200,
                      border: Border.all(color: AppColors.jabaliBlue, width: 2),
                      image: _profileImagePath != null
                          ? DecorationImage(
                              image: _profileImagePath!.startsWith('http')
                                  ? NetworkImage(_profileImagePath!)
                                  : FileImage(File(_profileImagePath!))
                                        as ImageProvider,
                              fit: BoxFit.cover,
                            )
                          : null,
                    ),
                    child: _profileImagePath == null
                        ? const Icon(Icons.person, size: 50, color: Colors.grey)
                        : null,
                  ),
                ),
                Positioned(
                  bottom: 0,
                  right: 0,
                  child: GestureDetector(
                    onTap: _pickProfileImage,
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: const BoxDecoration(
                        color: AppColors.jabaliBlue,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.camera_alt,
                        size: 16,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          _buildSectionTitle('معلومات المحل'),
          const SizedBox(height: 16),
          _buildTextField(
            controller: _shopNameController,
            label: 'اسم المحل',
            hint: 'اسم المحل التجاري',
            icon: Icons.storefront,
          ),
          const SizedBox(height: 16),

          _buildDropdown(
            label: 'حجم المحل',
            value: _selectedShopSize,
            items: ['كبير', 'متوسط', 'صغير'],
            icon: Icons.aspect_ratio,
            onChanged: (value) => setState(() => _selectedShopSize = value),
          ),
          const SizedBox(height: 16),
          _buildTextField(
            controller: _technicianCountController,
            label: 'عدد المهندسين/الفنيين',
            hint: '0',
            icon: Icons.people_outline,
            keyboardType: TextInputType.number,
          ),
          const SizedBox(height: 16),

          // Shop Phones
          _buildSectionTitle('أرقام المحل'),
          const SizedBox(height: 12),
          ..._buildDynamicPhoneFields(_shopPhoneControllers, 'رقم المحل'),
          if (_shopPhoneControllers.length < 3)
            TextButton.icon(
              onPressed: () => _addDynamicPhoneField(_shopPhoneControllers),
              icon: const Icon(Icons.add_circle_outline),
              label: const Text('إضافة رقم محل آخر'),
            ),
          const SizedBox(height: 24),

          _buildSectionTitle('معلومات المالك'),
          const SizedBox(height: 16),

          // اسم المالك (was Client Name)
          _buildTextField(
            controller: _nameController,
            label: 'اسم المالك',
            hint: 'أدخل اسم المالك',
            icon: Icons.person,
            validator: (value) {
              if (value == null || value.isEmpty) {
                return 'الرجاء إدخال اسم المالك';
              }
              return null;
            },
          ),
          const SizedBox(height: 16),

          // نوع العميل
          classificationsAsync.when(
            data: (classifications) {
              final types = classifications
                  .where((c) => c.type == 'client' || c.type == null)
                  .map((c) => c.name)
                  .toList();

              // Fallback if empty (e.g. before first sync)
              if (types.isEmpty) {
                types.addAll(_customerTypes);
              }

              // Ensure selected value is in the list
              if (_selectedType != null && !types.contains(_selectedType)) {
                types.add(_selectedType!);
              }

              return _buildDropdown(
                label: 'نوع العميل',
                value: _selectedType,
                items: types,
                icon: Icons.category,
                onChanged: (value) {
                  setState(() {
                    _selectedType = value;

                    // Clear Workshop Data if not workshop
                    if (value != 'ورشة / ميكانيكي' && value != 'محل قطع غيار') {
                      _workshopTypeController.clear();
                      for (var c in _installedSparePartsControllers) {
                        c.dispose();
                      }
                      _installedSparePartsControllers.clear();
                      _mostRequestedPartsController.clear();
                      _technicalNotesController.clear();
                    }

                    // Clear Oil Trader Data if not oil trader
                    if (value != 'بنشر / تاجر زيوت' &&
                        value != 'زيوت' &&
                        value != 'أخرى') {
                      _hasFlangeOils = false;
                      _selectedMostUsedOilType = null;
                      _selectedOilUsageReason = null;
                      _oilSalesIncreaseRequirementsController.clear();
                      _opinionAljabaliOilsController.clear();
                      _opinionCompetitorOilsController.clear();
                    }
                  });
                },
                validator: (value) {
                  if (value == null) return 'الرجاء اختيار نوع العميل';
                  return null;
                },
              );
            },
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, s) => Text('Error: $e'),
          ),
          const SizedBox(height: 16),

          // البريد الإلكتروني
          _buildTextField(
            controller: _emailController,
            label: 'البريد الإلكتروني',
            hint: 'example@domain.com',
            icon: Icons.email,
            validator: (value) {
              if (value != null && value.isNotEmpty) {
                if (!value.contains('@')) return 'بريد إلكتروني غير صحيح';
              }
              return null;
            },
          ),
          const SizedBox(height: 24),

          // أرقام الهاتف
          _buildSectionTitle('أرقام الهاتف'),
          const SizedBox(height: 12),
          ..._buildPhoneFields(),
          if (_phoneControllers.length < 3)
            TextButton.icon(
              onPressed: _addPhoneField,
              icon: const Icon(Icons.add_circle_outline),
              label: const Text('إضافة رقم آخر'),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.jabaliBlue,
              ),
            ),
          const SizedBox(height: 24),

          // الموقع
          _buildSectionTitle('الموقع'),
          const SizedBox(height: 16),

          citiesAsync.when(
            data: (cities) {
              final provinces = cities
                  .map((c) => c.governorate)
                  .where((g) => g != null)
                  .toSet()
                  .cast<String>()
                  .toList();

              // Fallback
              if (provinces.isEmpty) {
                provinces.addAll(YemenLocations.getProvinces());
              }

              // Add "Other" option
              if (!provinces.contains('أخرى')) {
                provinces.add('أخرى');
              }

              // Ensure selected province is in the list
              if (_selectedProvince != null &&
                  !provinces.contains(_selectedProvince) &&
                  _selectedProvince != 'أخرى') {
                provinces.add(_selectedProvince!);
              }

              return Column(
                children: [
                  // المحافظة
                  _buildDropdown(
                    label: 'المحافظة',
                    value:
                        _selectedProvince == 'أخرى' ||
                            (provinces.contains(_selectedProvince))
                        ? _selectedProvince
                        : 'أخرى',
                    items: provinces,
                    icon: Icons.location_city,
                    onChanged: (value) {
                      setState(() {
                        _selectedProvince = value;
                        _selectedDistrict = null;
                        if (value != 'أخرى') {
                          // Update sticky provider immediately when changed
                          if (value != 'أخرى') {
                            _lastSelectedLocation = {
                              'province': value,
                              'district': null,
                            };
                          }
                        }
                      });
                    },
                    validator: (value) {
                      if (value == null) return 'الرجاء اختيار المحافظة';
                      return null;
                    },
                  ),
                  if (_selectedProvince == 'أخرى')
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: _buildTextField(
                        controller: _customProvinceController,
                        label: 'اسم المحافظة',
                        hint: 'أدخل اسم المحافظة',
                        icon: Icons.edit_location,
                        validator: (value) {
                          if (_selectedProvince == 'أخرى' &&
                              (value == null || value.isEmpty)) {
                            return 'الرجاء إدخال اسم المحافظة';
                          }
                          return null;
                        },
                      ),
                    ),
                  const SizedBox(height: 16),

                  // المديرية
                  if (_selectedProvince != 'أخرى')
                    _buildDropdown(
                      label: 'المديرية',
                      value: _selectedDistrict,
                      items: _selectedProvince != null
                          ? (() {
                              final districts = cities
                                  .where(
                                    (c) => c.governorate == _selectedProvince,
                                  )
                                  .map((c) => c.name)
                                  .toList();
                              if (districts.isEmpty) {
                                final defaultDistricts = List<String>.from(
                                  YemenLocations.getDistricts(
                                    _selectedProvince!,
                                  ),
                                );

                                if (!defaultDistricts.contains('أخرى')) {
                                  defaultDistricts.add('أخرى');
                                }

                                if (_selectedDistrict != null &&
                                    !defaultDistricts.contains(
                                      _selectedDistrict,
                                    ) &&
                                    _selectedDistrict != 'أخرى') {
                                  defaultDistricts.add(_selectedDistrict!);
                                }
                                return defaultDistricts;
                              }

                              if (!districts.contains('أخرى')) {
                                districts.add('أخرى');
                              }

                              if (_selectedDistrict != null &&
                                  !districts.contains(_selectedDistrict) &&
                                  _selectedDistrict != 'أخرى') {
                                districts.add(_selectedDistrict!);
                              }
                              return districts;
                            })()
                          : [],
                      icon: Icons.location_on,
                      enabled: _selectedProvince != null,
                      onChanged: (value) {
                        setState(() => _selectedDistrict = value);
                        if (value != 'أخرى') {
                          // Update sticky provider
                          if (value != 'أخرى') {
                            _lastSelectedLocation = {
                              'province': _selectedProvince,
                              'district': value,
                            };
                          }
                        }
                      },
                      validator: (value) {
                        if (value == null) return 'الرجاء اختيار المديرية';
                        return null;
                      },
                    ),
                  if (_selectedDistrict == 'أخرى' ||
                      _selectedProvince == 'أخرى')
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: _buildTextField(
                        controller: _customDistrictController,
                        label: 'اسم المديرية',
                        hint: 'أدخل اسم المديرية',
                        icon: Icons.edit_location,
                        validator: (value) {
                          if ((_selectedDistrict == 'أخرى' ||
                                  _selectedProvince == 'أخرى') &&
                              (value == null || value.isEmpty)) {
                            return 'الرجاء إدخال اسم المديرية';
                          }
                          return null;
                        },
                      ),
                    ),
                ],
              );
            },
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, s) => Text('Error: $e'),
          ),
          const SizedBox(height: 16),

          // العنوان التفصيلي
          _buildTextField(
            controller: _addressController,
            label: 'العنوان التفصيلي',
            hint: 'مثال: شارع الستين، بجوار مسجد النور',
            icon: Icons.home,
            maxLines: 2,
            validator: (value) {
              if (value == null || value.isEmpty) {
                return 'الرجاء إدخال العنوان';
              }
              return null;
            },
          ),
          const SizedBox(height: 16),

          // الموقع الجغرافي (Hidden but status shown if needed, or completely hidden)
          // User requested: "hide the selection button... but location determination happens effectively and appears in the database"
          // We will show a small status indicator instead of a big button
          if (_isLoadingLocation)
            const Row(
              children: [
                SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                SizedBox(width: 8),
                Text(
                  'جاري مزامنة البيانات تلقائيا .......',
                  style: TextStyle(color: Colors.grey, fontSize: 12),
                ),
              ],
            )
          else if (_gpsLocation != null)
            Row(
              children: [
                const Icon(
                  Icons.check_circle,
                  color: AppColors.success,
                  size: 16,
                ),
                const SizedBox(width: 8),
                Text(
                  'تم مزامنة البيانات:',
                  style: const TextStyle(
                    color: AppColors.success,
                    fontSize: 12,
                  ),
                ),
              ],
            )
          else
            Row(
              children: [
                const Icon(Icons.error_outline, color: Colors.orange, size: 16),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'لم يتم مزامنة البيانات ',
                    style: TextStyle(color: Colors.orange, fontSize: 12),
                  ),
                ),
                TextButton.icon(
                  onPressed: _getCurrentLocation,
                  icon: const Icon(Icons.refresh, size: 16),
                  label: const Text('إعادة المحاولة'),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.jabaliBlue,
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(0, 0),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildCooperationAndSalesTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionTitle('العلاقة والتعاون'),
          const SizedBox(height: 16),
          _buildDropdown(
            label: 'مستوى التعاون',
            value: _selectedCooperationLevel,
            items: ['ممتاز', 'متوسط', 'منخفض'],
            icon: Icons.handshake,
            onChanged: (value) =>
                setState(() => _selectedCooperationLevel = value),
          ),
          const SizedBox(height: 16),
          SwitchListTile(
            title: const Text('هل لدى العميل انحياز؟'),
            value: _hasBias,
            onChanged: (value) => setState(() => _hasBias = value),
            activeColor: AppColors.jabaliGold,
          ),
          if (_hasBias)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: _buildTextField(
                controller: _biasCompanyNameController,
                label: 'اسم الشركة المنحاز لها',
                hint: 'اسم الشركة',
                icon: Icons.business,
              ),
            ),
          const SizedBox(height: 24),

          _buildSectionTitle('الموردون والبضاعة'),
          const SizedBox(height: 16),
          _buildTextField(
            controller: _mainSupplierNameController,
            label: 'اسم المورد الرئيسي',
            hint: 'اسم المورد',
            icon: Icons.local_shipping,
          ),
          const SizedBox(height: 16),
          _buildDropdown(
            label: 'مستوى رضا العميل عن المورد (1-5)',
            value: _supplierSatisfactionRating?.toString(),
            items: ['1', '2', '3', '4', '5'],
            icon: Icons.star_rate,
            onChanged: (value) => setState(
              () => _supplierSatisfactionRating = int.tryParse(value ?? ''),
            ),
          ),
          const SizedBox(height: 16),
          _buildDropdown(
            label: 'توافر بضاعة المنافسين',
            value: _selectedCompetitorGoodsAvailability,
            items: ['متوفر', 'غير متوفر', 'محدود'],
            icon: Icons.inventory_2,
            onChanged: (value) =>
                setState(() => _selectedCompetitorGoodsAvailability = value),
          ),
          const SizedBox(height: 16),
          _buildDropdown(
            label: 'توافر بضاعة الجبلي',
            value: _selectedAljabaliGoodsAvailability,
            items: ['متوفر', 'غير متوفر', 'محدود'],
            icon: Icons.inventory,
            onChanged: (value) =>
                setState(() => _selectedAljabaliGoodsAvailability = value),
          ),
          const SizedBox(height: 24),

          _buildSectionTitle('المبيعات'),
          const SizedBox(height: 16),
          _buildTextField(
            controller: _bestSellingItemAljabaliController,
            label: 'الصنف الأكثر مبيعًا (الجبلي)',
            hint: 'اسم الصنف',
            icon: Icons.trending_up,
          ),
          const SizedBox(height: 16),
          _buildTextField(
            controller: _bestSellingItemCompetitorsController,
            label: 'الصنف الأكثر مبيعًا (المنافسين)',
            hint: 'اسم الصنف',
            icon: Icons.trending_up,
          ),
          const SizedBox(height: 16),
          _buildTextField(
            controller: _quantitySoldController,
            label: 'عدد الكميات المباعة (اختياري)',
            hint: '0',
            icon: Icons.numbers,
            keyboardType: TextInputType.number,
          ),
        ],
      ),
    );
  }

  Widget _buildFeedbackAndSuggestionsTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionTitle('آراء ومقترحات'),
          const SizedBox(height: 16),
          _buildTextField(
            controller: _positiveFeedbackController,
            label: 'الكلام الإيجابي عن بضاعة الجبلي',
            hint: 'رأي العميل...',
            icon: Icons.thumb_up,
            maxLines: 3,
          ),
          const SizedBox(height: 16),
          _buildTextField(
            controller: _negativeFeedbackController,
            label: 'الكلام السلبي عن بضاعة الجبلي',
            hint: 'رأي العميل...',
            icon: Icons.thumb_down,
            maxLines: 3,
          ),
          const SizedBox(height: 16),
          _buildTextField(
            controller: _consumerComplaintsController,
            label: 'آراء وشكاوى المستهلكين',
            hint: 'الشكاوى...',
            icon: Icons.report_problem,
            maxLines: 3,
          ),
          const SizedBox(height: 24),

          _buildSectionTitle('المقترحات'),
          const SizedBox(height: 16),
          _buildTextField(
            controller: _suggestionsNewPartsController,
            label: 'مقترحات قطع جديدة',
            hint: 'اقتراحات...',
            icon: Icons.add_box,
            maxLines: 2,
          ),
          const SizedBox(height: 16),
          _buildTextField(
            controller: _suggestionsMetersController,
            label: 'مقترحات مترات',
            hint: 'اقتراحات...',
            icon: Icons.speed,
            maxLines: 2,
          ),
          const SizedBox(height: 16),
          _buildTextField(
            controller: _suggestionsUnavailableController,
            label: 'أصناف غير متوفرة',
            hint: 'الأصناف...',
            icon: Icons.remove_shopping_cart,
            maxLines: 2,
          ),
          const SizedBox(height: 16),
          _buildTextField(
            controller: _suggestionsImprovementController,
            label: 'مقترحات للتطوير والتحسين',
            hint: 'اقتراحات...',
            icon: Icons.upgrade,
            maxLines: 2,
          ),
        ],
      ),
    );
  }

  Widget _buildSpecificDataTab() {
    // Determine visibility based on client type
    final isWorkshop =
        _selectedType == 'ورشة / ميكانيكي' || _selectedType == 'محل قطع غيار';
    final isOilTrader =
        _selectedType == 'بنشر / تاجر زيوت' ||
        _selectedType == 'زيوت' ||
        _selectedType == 'أخرى';

    if (!isWorkshop && !isOilTrader) {
      return const Center(
        child: Text(
          'لا توجد بيانات مخصصة لهذا النوع من العملاء',
          style: TextStyle(color: Colors.grey),
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isWorkshop) ...[
            _buildSectionTitle('بيانات المهندسين (ورش / ميكانيكي)'),
            const SizedBox(height: 16),
            _buildTextField(
              controller: _workshopTypeController,
              label: 'نوع الورشة',
              hint: 'مثال: ميكانيك عام',
              icon: Icons.build,
            ),
            const SizedBox(height: 16),
            // Installed Spare Parts (Tags Input simulation)
            _buildSectionTitle('أنواع قطع الغيار التي يركبها'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                ..._installedSparePartsControllers.map(
                  (c) => Chip(
                    label: Text(c.text),
                    onDeleted: () {
                      setState(() {
                        _installedSparePartsControllers.remove(c);
                        c.dispose();
                      });
                    },
                  ),
                ),
                ActionChip(
                  label: const Text('إضافة'),
                  avatar: const Icon(Icons.add, size: 16),
                  onPressed: () {
                    _showAddTagDialog(context, (tag) {
                      setState(() {
                        _installedSparePartsControllers.add(
                          TextEditingController(text: tag),
                        );
                      });
                    });
                  },
                ),
              ],
            ),
            const SizedBox(height: 16),
            _buildTextField(
              controller: _mostRequestedPartsController,
              label: 'أكثر القطع طلبًا',
              hint: 'القطع...',
              icon: Icons.shopping_cart,
              maxLines: 2,
            ),
            const SizedBox(height: 16),
            _buildTextField(
              controller: _technicalNotesController,
              label: 'ملاحظات فنية على قطع الجبلي',
              hint: 'الملاحظات...',
              icon: Icons.note,
              maxLines: 2,
            ),
            const SizedBox(height: 24),
          ],

          if (isOilTrader) ...[
            _buildSectionTitle('بيانات البنشرية (بنشر / زيوت)'),
            const SizedBox(height: 16),
            SwitchListTile(
              title: const Text('هل لديه زيوت فلنج؟'),
              value: _hasFlangeOils,
              onChanged: (value) => setState(() => _hasFlangeOils = value),
              activeColor: AppColors.jabaliGold,
            ),
            const SizedBox(height: 16),
            _buildDropdown(
              label: 'الزيت الأكثر استخدامًا',
              value: _selectedMostUsedOilType,
              items: ['زيوت الجبلي', 'زيوت المنافسين'],
              icon: Icons.oil_barrel,
              onChanged: (value) =>
                  setState(() => _selectedMostUsedOilType = value),
            ),
            const SizedBox(height: 16),
            _buildDropdown(
              label: 'سبب استخدام هذا الزيت',
              value: _selectedOilUsageReason,
              items: ['سعر', 'جودة', 'طلب العملاء', 'توفر'],
              icon: Icons.question_mark,
              onChanged: (value) =>
                  setState(() => _selectedOilUsageReason = value),
            ),
            const SizedBox(height: 16),
            _buildTextField(
              controller: _oilSalesIncreaseRequirementsController,
              label: 'ما الذي يطلبه لزيادة تصريف زيوت الجبلي؟',
              hint: 'المتطلبات...',
              icon: Icons.trending_up,
              maxLines: 2,
            ),
            const SizedBox(height: 16),
            _buildTextField(
              controller: _opinionAljabaliOilsController,
              label: 'رأيه في زيوت الجبلي',
              hint: 'الرأي...',
              icon: Icons.comment,
              maxLines: 2,
            ),
            const SizedBox(height: 16),
            _buildTextField(
              controller: _opinionCompetitorOilsController,
              label: 'رأيه في الزيوت المنافسة',
              hint: 'الرأي...',
              icon: Icons.comment,
              maxLines: 2,
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _showAddTagDialog(
    BuildContext context,
    Function(String) onAdd,
  ) async {
    final controller = TextEditingController();
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('إضافة نوع قطعة'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(hintText: 'أدخل النوع'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () {
              if (controller.text.isNotEmpty) {
                onAdd(controller.text);
                Navigator.pop(context);
              }
            },
            child: const Text('إضافة'),
          ),
        ],
      ),
    );
  }

  Widget _buildEvaluationAndNotesTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionTitle('تقييم العميل'),
          const SizedBox(height: 16),

          _buildDropdown(
            label: 'درجة الأهمية',
            value: _selectedImportance,
            items: _importanceLevels,
            icon: Icons.star,
            onChanged: (value) => setState(() => _selectedImportance = value),
            hint: 'A: عميل مهم جداً، B: عميل مهم...',
          ),

          // خيار: هل هو وكيل؟
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade300),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.jabaliGold.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.verified,
                    color: AppColors.jabaliGold,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'هل العميل وكيل أيضاً؟',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'الوكلاء لديهم صلاحيات ومميزات إضافية',
                        style: TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: _isAgent,
                  onChanged: (value) => setState(() => _isAgent = value),
                  activeThumbColor: AppColors.jabaliGold,
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          _buildInfoCard(
            'معلومات التقييم',
            'سيتم تحديث تقييم العميل تلقائياً بناءً على:\n'
                '• حجم المشتريات\n'
                '• انتظام الزيارات\n'
                '• الالتزام بالدفع',
          ),
          const SizedBox(height: 16),

          // تاريخ آخر زيارة
          _buildDatePicker(
            label: 'تاريخ آخر زيارة',
            selectedDate: _lastVisit,
            onDateSelected: (date) => setState(() => _lastVisit = date),
          ),

          const SizedBox(height: 24),
          _buildSectionTitle('ملاحظات إضافية'),
          const SizedBox(height: 16),

          _buildTextField(
            controller: _notesController,
            label: 'الملاحظات',
            hint: 'أضف أي ملاحظات مهمة عن العميل...',
            icon: Icons.note,
            maxLines: 8,
          ),
          const SizedBox(height: 16),

          _buildImageUploadSection(),
        ],
      ),
    );
  }

  List<Widget> _buildPhoneFields() {
    return List.generate(_phoneControllers.length, (index) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(
          children: [
            Expanded(
              child: TextFormField(
                controller: _phoneControllers[index],
                keyboardType: TextInputType.phone,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(9),
                ],
                decoration: InputDecoration(
                  labelText: 'رقم الهاتف ${index + 1}',
                  hintText: '777123456',
                  prefixIcon: const Icon(Icons.phone),
                  // prefixText: '+967 ', // Removed as requested
                  prefixStyle: const TextStyle(
                    color: AppColors.jabaliBlue,
                    fontWeight: FontWeight.bold,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  filled: true,
                  fillColor: Colors.white,
                ),
                validator: (value) {
                  if (index == 0 && (value == null || value.isEmpty)) {
                    return 'الرجاء إدخال رقم الهاتف';
                  }
                  if (value != null && value.isNotEmpty) {
                    if (value.length < 6 || value.length > 9) {
                      return 'رقم الهاتف يجب أن يكون بين 6 و 9 أرقام';
                    }
                  }
                  return null;
                },
              ),
            ),
            if (_phoneControllers.length > 1)
              IconButton(
                icon: const Icon(Icons.remove_circle, color: AppColors.danger),
                onPressed: () => _removePhoneField(index),
              ),
          ],
        ),
      );
    });
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    int maxLines = 1,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      maxLines: maxLines,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: Icon(icon),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        filled: true,
        fillColor: Colors.white,
      ),
      validator: validator,
    );
  }

  Widget _buildDropdown({
    required String label,
    required String? value,
    required List<String> items,
    required IconData icon,
    required void Function(String?) onChanged,
    String? Function(String?)? validator,
    String? hint,
    bool enabled = true,
  }) {
    return DropdownButtonFormField<String>(
      initialValue: value,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        filled: true,
        fillColor: enabled ? Colors.white : Colors.grey.shade100,
        hintText: hint,
      ),
      items: items.map((item) {
        return DropdownMenuItem(value: item, child: Text(item));
      }).toList(),
      onChanged: enabled ? onChanged : null,
      validator: validator,
    );
  }

  Widget _buildSectionTitle(String title) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 20,
          decoration: BoxDecoration(
            color: AppColors.jabaliBlue,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
        ),
      ],
    );
  }

  Future<void> _getCurrentLocation() async {
    if (!mounted) return;
    setState(() => _isLoadingLocation = true);

    try {
      // Check if location services are enabled
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('الرجاء تفعيل خدمات الموقع (GPS)')),
          );
        }
        setState(() => _isLoadingLocation = false);
        return;
      }

      // Check permission
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('تم رفض صلاحية الموقع')),
            );
          }
          setState(() => _isLoadingLocation = false);
          return;
        }
      }
      if (permission == LocationPermission.deniedForever) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'صلاحية الموقع مرفوضة بشكل دائم. الرجاء تفعيلها من الإعدادات',
              ),
            ),
          );
        }
        setState(() => _isLoadingLocation = false);
        return;
      }

      // 1. Try to get last known position first (fastest)
      Position? position = await Geolocator.getLastKnownPosition();

      // 2. If no last known position, request current position with longer timeout
      if (position == null) {
        try {
          position = await Geolocator.getCurrentPosition(
            locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.high, // Try high accuracy first
              timeLimit: Duration(seconds: 10), // Increased to 10s
            ),
          );
        } catch (e) {
          // If high accuracy fails, try balanced/low
          try {
            position = await Geolocator.getCurrentPosition(
              locationSettings: const LocationSettings(
                accuracy: LocationAccuracy.low,
                timeLimit: Duration(seconds: 10),
              ),
            );
          } catch (e) {
            // Ignore
          }
        }
      }

      if (position != null) {
        if (mounted) {
          setState(() {
            _gpsLocation = '${position!.latitude},${position!.longitude}';
            _isLoadingLocation = false;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('تم تحديث البيانات بنجاح'),
              backgroundColor: AppColors.success,
            ),
          );
        }
      } else {
        throw Exception('تعذر تحديد الموقع، يرجى المحاولة مرة أخرى');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoadingLocation = false);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('خطأ في تحديد الموقع: $e')));
      }
    }
  }

  Future<void> _pickImage(
    ImageSource source,
    List<String> targetList,
    StateSetter setState,
  ) async {
    try {
      if (source == ImageSource.gallery) {
        final List<XFile> photos = await _imagePicker.pickMultiImage(
          maxWidth: 1920,
          maxHeight: 1080,
          imageQuality: 85,
        );

        if (photos.isNotEmpty) {
          setState(() {
            targetList.addAll(photos.map((p) => p.path));
          });

          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('تم إضافة ${photos.length} صور بنجاح'),
                backgroundColor: AppColors.success,
              ),
            );
          }
        }
      } else {
        final XFile? photo = await _imagePicker.pickImage(
          source: source,
          maxWidth: 1920,
          maxHeight: 1080,
          imageQuality: 85,
        );

        if (photo != null) {
          setState(() {
            targetList.add(photo.path);
          });

          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('تم إضافة الصورة بنجاح'),
                backgroundColor: AppColors.success,
              ),
            );
          }
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('خطأ في اختيار الصورة: $e')));
      }
    }
  }

  void _showImageSourceDialog(List<String> targetList) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext context) {
        return SafeArea(
          child: Wrap(
            children: <Widget>[
              ListTile(
                leading: const Icon(
                  Icons.camera_alt,
                  color: AppColors.jabaliBlue,
                ),
                title: const Text('التقاط صورة'),
                onTap: () {
                  Navigator.pop(context);
                  _pickImage(ImageSource.camera, targetList, setState);
                },
              ),
              ListTile(
                leading: const Icon(
                  Icons.photo_library,
                  color: AppColors.jabaliBlue,
                ),
                title: const Text('اختيار من المعرض'),
                onTap: () {
                  Navigator.pop(context);
                  _pickImage(ImageSource.gallery, targetList, setState);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  void _removeImage(int index, List<String> targetList) {
    setState(() {
      targetList.removeAt(index);
    });
  }

  Widget _buildImageUploadSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // _buildSingleImageSection('صور عامة', _imagePaths, Icons.image),
        // const SizedBox(height: 24),
        _buildSingleImageSection(
          'صور داخل المحل',
          _insideImagePaths,
          Icons.storefront,
        ),
        const SizedBox(height: 24),
        _buildSingleImageSection(
          'صور خارج المحل',
          _outsideImagePaths,
          Icons.store,
        ),
      ],
    );
  }

  Widget _buildSingleImageSection(
    String title,
    List<String> imageList,
    IconData icon,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: AppColors.jabaliBlue, size: 20),
            const SizedBox(width: 8),
            Text(
              title,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (imageList.isNotEmpty) ...[
          SizedBox(
            height: 120,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: imageList.length,
              itemBuilder: (context, index) {
                return Container(
                  margin: const EdgeInsets.only(left: 8),
                  width: 120,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  child: Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.file(
                          File(imageList[index]),
                          width: 120,
                          height: 120,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) {
                            if (imageList[index].startsWith('http')) {
                              return Image.network(
                                imageList[index],
                                width: 120,
                                height: 120,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) {
                                  return Container(
                                    color: Colors.grey.shade200,
                                    child: const Icon(Icons.image, size: 40),
                                  );
                                },
                              );
                            }
                            return Container(
                              color: Colors.grey.shade200,
                              child: const Icon(Icons.broken_image, size: 40),
                            );
                          },
                        ),
                      ),
                      Positioned(
                        top: 4,
                        left: 4,
                        child: GestureDetector(
                          onTap: () => _removeImage(index, imageList),
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: const BoxDecoration(
                              color: AppColors.danger,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.close,
                              size: 16,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 16),
        ],
        InkWell(
          onTap: () => _showImageSourceDialog(imageList),
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: Colors.grey.shade300,
                style: BorderStyle.solid,
              ),
            ),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.jabaliBlue.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.add_a_photo,
                    size: 40,
                    color: AppColors.jabaliBlue,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  imageList.isEmpty ? 'إضافة صورة' : 'إضافة صورة أخرى',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  imageList.isEmpty
                      ? 'اضغط لالتقاط صورة'
                      : '${imageList.length} صور مضافة',
                  style: TextStyle(
                    fontSize: 12,
                    color: imageList.isNotEmpty
                        ? AppColors.success
                        : Colors.grey,
                    fontWeight: imageList.isNotEmpty
                        ? FontWeight.bold
                        : FontWeight.normal,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildInfoCard(String title, String content) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.jabaliBlue.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.jabaliBlue.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.info_outline,
                color: AppColors.jabaliBlue,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: AppColors.jabaliBlue,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            content,
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDatePicker({
    required String label,
    required DateTime? selectedDate,
    required Function(DateTime) onDateSelected,
  }) {
    return InkWell(
      onTap: () async {
        final DateTime? picked = await showDatePicker(
          context: context,
          initialDate: selectedDate ?? DateTime.now(),
          firstDate: DateTime(2000),
          lastDate: DateTime(2100),
        );
        if (picked != null) {
          onDateSelected(picked);
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            Icon(Icons.calendar_today, color: Colors.grey.shade600),
            const SizedBox(width: 12),
            Text(
              selectedDate != null
                  ? '${selectedDate.year}-${selectedDate.month}-${selectedDate.day}'
                  : label,
              style: TextStyle(
                color: selectedDate != null
                    ? Colors.black
                    : Colors.grey.shade600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomButtons() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: TextButton(
              onPressed: () {
                Navigator.pop(context);
              },
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(color: Colors.grey.shade300),
                ),
                foregroundColor: Colors.grey.shade700,
              ),
              child: const Text(
                'إلغاء',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 2,
            child: ElevatedButton(
              onPressed: () async {
                if (_formKey.currentState!.validate()) {
                  final controller = ref.read(
                    clientControllerProvider.notifier,
                  );

                  // Check for duplicate name if adding new client
                  if (widget.clientId == null) {
                    final existingClients = await ref.read(
                      clientsProvider.future,
                    );

                    try {
                      final duplicates = existingClients.where(
                        (c) => c.name == _nameController.text,
                      );

                      if (duplicates.isNotEmpty) {
                        final duplicate = duplicates.first;
                        if (mounted) {
                          final shouldAddEmployee = await showDialog<bool>(
                            context: context,
                            builder: (context) => AlertDialog(
                              title: const Text('تنبيه'),
                              content: const Text(
                                'هذا العميل مسجل مسبقًا، هل ترغب بإضافة فرع للعميل او موظف يعمل لدى هذا العميل؟',
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () =>
                                      Navigator.pop(context, false),
                                  child: const Text('إلغاء'),
                                ),
                                ElevatedButton(
                                  onPressed: () => Navigator.pop(context, true),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.jabaliBlue,
                                    foregroundColor: Colors.white,
                                  ),
                                  child: const Text('نعم، أضف موظف'),
                                ),
                              ],
                            ),
                          );

                          if (shouldAddEmployee == true) {
                            if (mounted) {
                              Navigator.pop(context); // Close form
                              showDialog(
                                context: context,
                                builder: (_) => ClientEmployeeFormDialog(
                                  clientId: duplicate.id,
                                ),
                              );
                            }
                            return;
                          } else {
                            return; // Cancel save
                          }
                        }
                      }
                    } catch (e) {
                      // No duplicate found, proceed
                    }
                  }

                  // Create client companion
                  final client = ClientsCompanion(
                    id: widget.clientId != null
                        ? drift.Value(widget.clientId!)
                        : const drift.Value.absent(),
                    name: drift.Value(_nameController.text),
                    category: drift.Value(_selectedType),
                    phone: drift.Value(
                      _phoneControllers.map((c) => c.text).toList(),
                    ),
                    address: drift.Value(_addressController.text),
                    gpsLocation: drift.Value(_gpsLocation),
                    images: drift.Value(_imagePaths),
                    imagesInside: drift.Value(_insideImagePaths),
                    imagesOutside: drift.Value(_outsideImagePaths),
                    profileImage: drift.Value(_profileImagePath),
                    email: drift.Value(_emailController.text),
                    notes: drift.Value(_notesController.text),
                    province: drift.Value(_selectedProvince),
                    district: drift.Value(_selectedDistrict),
                    importance: drift.Value(_selectedImportance),
                    loyaltyLevel: drift.Value(_selectedLoyaltyLevel),
                    isAgent: drift.Value(_isAgent),
                    lastVisit: drift.Value(_lastVisit),

                    // New Comprehensive Fields
                    shopName: drift.Value(_shopNameController.text),
                    shopPhones: drift.Value(
                      _shopPhoneControllers.map((c) => c.text).toList(),
                    ),
                    ownerName: drift.Value(_ownerNameController.text),
                    ownerPhones: drift.Value(
                      _ownerPhoneControllers.map((c) => c.text).toList(),
                    ),
                    shopSize: drift.Value(_selectedShopSize),
                    technicianCount: drift.Value(
                      int.tryParse(_technicianCountController.text),
                    ),

                    cooperationLevel: drift.Value(_selectedCooperationLevel),
                    hasBias: drift.Value(_hasBias),
                    biasCompanyName: drift.Value(
                      _biasCompanyNameController.text,
                    ),

                    mainSupplierName: drift.Value(
                      _mainSupplierNameController.text,
                    ),
                    supplierSatisfactionRating: drift.Value(
                      _supplierSatisfactionRating,
                    ),
                    competitorGoodsAvailability: drift.Value(
                      _selectedCompetitorGoodsAvailability,
                    ),
                    aljabaliGoodsAvailability: drift.Value(
                      _selectedAljabaliGoodsAvailability,
                    ),

                    bestSellingItemAljabali: drift.Value(
                      _bestSellingItemAljabaliController.text,
                    ),
                    bestSellingItemCompetitors: drift.Value(
                      _bestSellingItemCompetitorsController.text,
                    ),
                    quantitySold: drift.Value(
                      int.tryParse(_quantitySoldController.text),
                    ),

                    positiveFeedback: drift.Value(
                      _positiveFeedbackController.text,
                    ),
                    negativeFeedback: drift.Value(
                      _negativeFeedbackController.text,
                    ),
                    consumerComplaints: drift.Value(
                      _consumerComplaintsController.text,
                    ),

                    suggestionsNewParts: drift.Value(
                      _suggestionsNewPartsController.text,
                    ),
                    suggestionsMeters: drift.Value(
                      _suggestionsMetersController.text,
                    ),
                    suggestionsUnavailable: drift.Value(
                      _suggestionsUnavailableController.text,
                    ),
                    suggestionsImprovement: drift.Value(
                      _suggestionsImprovementController.text,
                    ),

                    workshopType: drift.Value(_workshopTypeController.text),
                    installedSparePartsTypes: drift.Value(
                      _installedSparePartsControllers
                          .map((c) => c.text)
                          .toList(),
                    ),
                    mostRequestedParts: drift.Value(
                      _mostRequestedPartsController.text,
                    ),
                    technicalNotes: drift.Value(_technicalNotesController.text),

                    hasFlangeOils: drift.Value(_hasFlangeOils),
                    mostUsedOilType: drift.Value(_selectedMostUsedOilType),
                    oilUsageReason: drift.Value(_selectedOilUsageReason),
                    oilSalesIncreaseRequirements: drift.Value(
                      _oilSalesIncreaseRequirementsController.text,
                    ),
                    opinionAljabaliOils: drift.Value(
                      _opinionAljabaliOilsController.text,
                    ),
                    opinionCompetitorOils: drift.Value(
                      _opinionCompetitorOilsController.text,
                    ),
                  );

                  if (widget.clientId != null) {
                    // Update existing
                    await controller.updateClient(client);
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('تم تحديث بيانات العميل بنجاح'),
                          backgroundColor: AppColors.success,
                        ),
                      );
                    }
                  } else {
                    // Add new
                    await controller.addClient(client);
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('تم إضافة العميل بنجاح'),
                          backgroundColor: AppColors.success,
                        ),
                      );
                    }
                  }

                  if (mounted) {
                    Navigator.pop(context);
                  }
                } else {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'يرجى التأكد من ملء جميع الحقول المطلوبة',
                        ),
                        backgroundColor: AppColors.danger,
                      ),
                    );
                  }
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor:
                    AppColors.jabaliBlue, // Changed to Blue for premium feel
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                elevation: 2,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.check_circle_outline, size: 20),
                  SizedBox(width: 8),
                  Text(
                    'حفظ وإرسال',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
