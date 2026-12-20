import 'package:flutter/material.dart';
import '../core/app_colors.dart';
import 'home_screen.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool _isLogin = true;
  bool _obscurePassword = true;
  bool _rememberMe = false;

  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _loginController = TextEditingController(text: 'gulferuz@bizmap.uz');
  final _passwordController = TextEditingController(text: '12345678');

  @override
  void dispose() {
    _nameController.dispose();
    _loginController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _submitAuth() {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final userName = _isLogin
        ? 'Gulferuz U.'
        : (_nameController.text.trim().isEmpty
            ? 'Gulferuz U.'
            : _nameController.text.trim());

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => HomeScreen(userName: userName),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = MediaQuery.of(context).size.width < 920;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: isMobile
          ? SingleChildScrollView(
              child: Column(
                children: [
                  _buildLeftHeroBanner(isMobile: true),
                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: _buildAuthCard(isMobile: true),
                  ),
                ],
              ),
            )
          : Row(
              children: [
                Expanded(
                  flex: 11,
                  child: _buildLeftHeroBanner(isMobile: false),
                ),
                Expanded(
                  flex: 10,
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 40,
                        vertical: 24,
                      ),
                      child: _buildAuthCard(isMobile: false),
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildLeftHeroBanner({required bool isMobile}) {
    return SizedBox(
      height: isMobile ? 410 : double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Фоновое изображение dashboard.jpg
          Image.asset(
            'assets/image/dashboard.jpg',
            fit: BoxFit.cover,
            alignment: Alignment.center,
            errorBuilder: (context, error, stackTrace) {
              return Container(color: const Color(0xFFD6DCFF));
            },
          ),
          // Градиент сверху (светлый под тёмный заголовок) и снизу (тёмный под белые бейджи)
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  const Color(0xFFEEF0FF).withValues(alpha: 0.94),
                  const Color(0xFFD6DCFF).withValues(alpha: 0.72),
                  const Color(0xFF1E294B).withValues(alpha: 0.45),
                  const Color(0xFF0F172A).withValues(alpha: 0.82),
                ],
                stops: const [0.0, 0.38, 0.68, 1.0],
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: isMobile ? 24 : 56,
                vertical: isMobile ? 24 : 44,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const BizMapLogo(size: 32),
                  SizedBox(height: isMobile ? 20 : 36),
                  Text(
                    'Твой бизнес\nначинается\nс правильного места',
                    style: TextStyle(
                      fontSize: isMobile ? 26 : 38,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                      height: 1.15,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Аналитика. Проверенные локации.\nВозможности для роста.',
                    style: TextStyle(
                      fontSize: isMobile ? 14 : 16,
                      color: AppColors.textSecondary,
                      height: 1.45,
                    ),
                  ),
                  const Spacer(),
                  _featureBadge(
                    Icons.verified_user_rounded,
                    'Проверенные\nобъявления',
                  ),
                  const SizedBox(height: 12),
                  _featureBadge(
                    Icons.bar_chart_rounded,
                    'Аналитика\nрынка',
                  ),
                  const SizedBox(height: 12),
                  _featureBadge(
                    Icons.account_balance_rounded,
                    'Гранты и\nфинансирование',
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _featureBadge(IconData icon, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.92),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: Colors.white, size: 20),
        ),
        const SizedBox(width: 12),
        Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            height: 1.25,
          ),
        ),
      ],
    );
  }

  Widget _buildAuthCard({required bool isMobile}) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 440),
      padding: EdgeInsets.all(isMobile ? 22 : 34),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1E293B).withValues(alpha: 0.08),
            blurRadius: 32,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: _tabItem(
                    title: 'Вход',
                    active: _isLogin,
                    onTap: () => setState(() => _isLogin = true),
                  ),
                ),
                Expanded(
                  child: _tabItem(
                    title: 'Регистрация',
                    active: !_isLogin,
                    onTap: () => setState(() => _isLogin = false),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 26),
            Text(
              _isLogin ? 'Добро пожаловать!' : 'Создать аккаунт',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              _isLogin
                  ? 'Войдите в свой аккаунт'
                  : 'Заполните данные для старта в BizMap',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13.5,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 24),
            if (!_isLogin) ...[
              TextFormField(
                controller: _nameController,
                decoration: _inputDecoration(
                  hint: 'Имя и фамилия (например, Gulferuz U.)',
                  icon: Icons.person_outline_rounded,
                ),
              ),
              const SizedBox(height: 14),
            ],
            TextFormField(
              controller: _loginController,
              validator: (val) => (val == null || val.trim().isEmpty)
                  ? 'Введите email или телефон'
                  : null,
              decoration: _inputDecoration(
                hint: 'Email или номер телефона',
                icon: Icons.mail_outline_rounded,
              ),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _passwordController,
              obscureText: _obscurePassword,
              validator: (val) => (val == null || val.length < 4)
                  ? 'Минимум 4 символа'
                  : null,
              decoration: _inputDecoration(
                hint: 'Пароль',
                icon: Icons.lock_outline_rounded,
                suffix: IconButton(
                  icon: Icon(
                    _obscurePassword
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    size: 19,
                    color: AppColors.textMuted,
                  ),
                  onPressed: () =>
                      setState(() => _obscurePassword = !_obscurePassword),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                SizedBox(
                  height: 24,
                  width: 24,
                  child: Checkbox(
                    value: _rememberMe,
                    activeColor: AppColors.primary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(5),
                    ),
                    onChanged: (v) => setState(() => _rememberMe = v ?? false),
                  ),
                ),
                const SizedBox(width: 8),
                const Text(
                  'Запомнить меня',
                  style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                ),
                const Spacer(),
                if (_isLogin)
                  TextButton(
                    onPressed: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Код восстановления отправлен на email'),
                        ),
                      );
                    },
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: const Text(
                      'Забыли пароль?',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _submitAuth,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                _isLogin ? 'Войти  →' : 'Зарегистрироваться  →',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                const Expanded(child: Divider(color: AppColors.border)),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    'или',
                    style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                  ),
                ),
                const Expanded(child: Divider(color: AppColors.border)),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _socialButton(
                    label: 'Google',
                    icon: Icons.g_mobiledata_rounded,
                    iconColor: const Color(0xFFDB4437),
                    onTap: _submitAuth,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _socialButton(
                    label: 'Telegram',
                    icon: Icons.send_rounded,
                    iconColor: const Color(0xFF229ED9),
                    onTap: _submitAuth,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  _isLogin ? 'Нет аккаунта? ' : 'Уже есть аккаунт? ',
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppColors.textSecondary,
                  ),
                ),
                GestureDetector(
                  onTap: () => setState(() => _isLogin = !_isLogin),
                  child: Text(
                    _isLogin ? 'Зарегистрируйтесь' : 'Войдите',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _tabItem({
    required String title,
    required bool active,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: active ? AppColors.primary : AppColors.border,
              width: active ? 2.5 : 1,
            ),
          ),
        ),
        child: Text(
          title,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 15,
            fontWeight: active ? FontWeight.w700 : FontWeight.w500,
            color: active ? AppColors.primary : AppColors.textMuted,
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDecoration({
    required String hint,
    required IconData icon,
    Widget? suffix,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: AppColors.textMuted, fontSize: 13.5),
      prefixIcon: Icon(icon, size: 19, color: AppColors.textMuted),
      suffixIcon: suffix,
      filled: true,
      fillColor: const Color(0xFFF8FAFC),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
      ),
    );
  }

  Widget _socialButton({
    required String label,
    required IconData icon,
    required Color iconColor,
    required VoidCallback onTap,
  }) {
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, color: iconColor, size: 20),
      label: Text(
        label,
        style: const TextStyle(
          color: AppColors.textPrimary,
          fontWeight: FontWeight.w600,
          fontSize: 13.5,
        ),
      ),
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 12),
        side: const BorderSide(color: AppColors.border),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }
}