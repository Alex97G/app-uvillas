import 'package:flutter/material.dart';
import 'config/theme.dart';
import 'screens/home_screen.dart';
import 'screens/history_screen.dart';
import 'services/classifier_service.dart';
import 'services/storage_service.dart';
import 'services/camera_service.dart';
import 'package:camera/camera.dart';
import 'services/auth_controller.dart';
import 'screens/auth_screen.dart';
import 'screens/account_screen.dart';

class UvillasWorkspace extends StatefulWidget {
  final AuthController auth;
  final List<CameraDescription> cameras;
  final ClassifierService? classifier;
  final StorageService? storage;
  final CameraService? camera;
  const UvillasWorkspace({
    super.key,
    required this.auth,
    this.cameras = const [],
    this.classifier,
    this.storage,
    this.camera,
  });

  @override
  State<UvillasWorkspace> createState() => _UvillasWorkspaceState();
}

class _UvillasWorkspaceState extends State<UvillasWorkspace> {
  // Services — shared across the app
  late final ClassifierService classifierService =
      widget.classifier ?? ClassifierService();
  late final StorageService storageService =
      widget.storage ?? StorageService(ownerId: widget.auth.user?.id);
  late final CameraService cameraService = widget.camera ?? CameraService();

  int _currentIndex = 0;
  bool _isLoading = true;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _initServices();
  }

  Future<void> _initServices() async {
    try {
      await classifierService.initialize();
      try {
        await storageService.initialize();
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError = e.toString();
      });
    }
  }

  @override
  void dispose() {
    classifierService.dispose();
    storageService.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _isLoading
        ? _buildLoadingScreen()
        : _loadError != null
        ? _buildErrorScreen()
        : _buildMainScreen();
  }

  Widget _buildLoadingScreen() {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Icono de uvilla
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.0, end: 1.0),
              duration: const Duration(milliseconds: 1200),
              builder: (context, value, child) {
                return Transform.scale(
                  scale: 0.5 + (value * 0.5),
                  child: Opacity(
                    opacity: value,
                    child: const Text('🟠', style: TextStyle(fontSize: 80)),
                  ),
                );
              },
            ),
            const SizedBox(height: 24),
            ShaderMask(
              shaderCallback: (bounds) =>
                  AppColors.primaryGradient.createShader(bounds),
              child: const Text(
                'Uvilla AI',
                style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                  letterSpacing: -1,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Cargando modelos de IA...',
              style: TextStyle(fontSize: 14, color: AppColors.textMuted),
            ),
            const SizedBox(height: 32),
            SizedBox(
              width: 200,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  backgroundColor: AppColors.surfaceCard,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    AppColors.primaryLight,
                  ),
                  minHeight: 4,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorScreen() {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.error_outline_rounded,
                size: 64,
                color: AppColors.error,
              ),
              const SizedBox(height: 16),
              const Text(
                'Error al inicializar',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _loadError ?? 'Error desconocido',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: () {
                  setState(() {
                    _isLoading = true;
                    _loadError = null;
                  });
                  _initServices();
                },
                icon: const Icon(Icons.refresh),
                label: const Text('Reintentar'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMainScreen() {
    final screens = [
      HomeScreen(
        classifierService: classifierService,
        storageService: storageService,
        cameraService: cameraService,
        cameras: widget.cameras,
      ),
      HistoryScreen(storageService: storageService),
      AccountScreen(controller: widget.auth),
    ];

    return Scaffold(
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        child: screens[_currentIndex],
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.3),
              blurRadius: 16,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildNavItem(
                  icon: Icons.home_rounded,
                  label: 'Inicio',
                  index: 0,
                ),
                _buildNavItem(
                  icon: Icons.history_rounded,
                  label: 'Historial',
                  index: 1,
                ),
                _buildNavItem(
                  icon: Icons.person_rounded,
                  label: 'Cuenta',
                  index: 2,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem({
    required IconData icon,
    required String label,
    required int index,
  }) {
    final isSelected = _currentIndex == index;

    return GestureDetector(
      onTap: () => setState(() => _currentIndex = index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeInOut,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.primary.withValues(alpha: 0.15)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              color: isSelected ? AppColors.primaryLight : AppColors.textMuted,
              size: 24,
            ),
            if (isSelected) ...[
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  color: AppColors.primaryLight,
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class UvillasApp extends StatefulWidget {
  final List<CameraDescription> cameras;
  final ClassifierService? classifier;
  final StorageService? storage;
  final CameraService? camera;
  final AuthController? auth;
  const UvillasApp({
    super.key,
    this.cameras = const [],
    this.classifier,
    this.storage,
    this.camera,
    this.auth,
  });
  @override
  State<UvillasApp> createState() => _UvillasAppState();
}

class _UvillasAppState extends State<UvillasApp> {
  late final AuthController _auth = widget.auth ?? AuthController();
  @override
  void initState() {
    super.initState();
    _auth.initialize();
  }

  @override
  void dispose() {
    if (widget.auth == null) _auth.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SessionScope(
    controller: _auth,
    child: ListenableBuilder(
      listenable: _auth,
      builder: (context, _) => MaterialApp(
        key: ValueKey(_auth.initializing ? 'initializing' : _auth.sessionKey),
        title: 'Uvilla AI',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.darkTheme,
        home: _auth.initializing
            ? const Scaffold(body: Center(child: CircularProgressIndicator()))
            : !_auth.hasSession
            ? AuthScreen(controller: _auth)
            : UvillasWorkspace(
                key: ValueKey(_auth.sessionKey),
                auth: _auth,
                cameras: widget.cameras,
                classifier: widget.classifier,
                storage: widget.storage,
                camera: widget.camera,
              ),
      ),
    ),
  );
}
