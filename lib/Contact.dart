// lib/contact_screen.dart

import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:pharma_health_expo/api_services/event_contact_api_service.dart';
import 'package:pharma_health_expo/model/event_contact_model.dart';
import '../providers/theme_provider.dart';
import '../main.dart';
import '../model/app_theme_data.dart';
import 'global/app_config.dart';
import 'main/welcome_page.dart';

class ContactScreen extends StatefulWidget {
  const ContactScreen({Key? key}) : super(key: key);

  @override
  _ContactScreenState createState() => _ContactScreenState();
}

class _ContactScreenState extends State<ContactScreen> {
  final EventContactApiService _apiService = EventContactApiService();
  late Future<Map<String, dynamic>> _dataFuture;

  @override
  void initState() {
    super.initState();
    _dataFuture = _fetchAllData();
  }

  Future<Map<String, dynamic>> _fetchAllData() async {
    final eventDetails = await _apiService.fetchEventDetails();

    final response = await http.get(Uri.parse(AppConfig.appSettingsUrl));
    String email = "N/A";
    String phone = "N/A";
    String logoPath = "";

    if (response.statusCode == 200) {
      final json = jsonDecode(response.body);
      if (json['data'] != null) {
        email = json['data']['contact_email']?['value'] ?? "N/A";
        phone = json['data']['support_phone']?['value'] ?? "N/A";

        if (json['data']['logo'] != null) {
          logoPath = json['data']['logo'].toString();
        }
      }
    }

    return {
      'event': eventDetails,
      'email': email,
      'phone': phone,
      'logo': logoPath,
    };
  }

  Future<void> _launchMapUrl(String address) async {
    final Uri url = Uri.parse(
        'https://www.google.com/maps/place/DoubleTree+by+Hilton+Casablanca+City+Centre/@33.5957982,-7.6026141,17z/data=!4m9!3m8!1s0xda7cd8eb45d3459:0x52164eacaf45beb2!5m2!4m1!1i2!8m2!3d33.5957938!4d-7.6000392!16s%2Fg%2F11mstmwb5b?entry=ttu&g_ep=EgoyMDI2MDYxNi4wIKXMDSoASAFQAw%3D%3D?q=${Uri.encodeComponent(address)}');

    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open Google Maps.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);
    final theme = themeProvider.currentTheme;

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: Text(
          'Contact & Info',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 18,
            color: theme.whiteColor,
          ),
        ),
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new, color: theme.whiteColor, size: 20),
          onPressed: () async {
            SharedPreferences prefs = await SharedPreferences.getInstance();
            prefs.setString("Data", "99");
            Navigator.pushReplacement(context, MaterialPageRoute(builder: (context) => const WelcomPage()));
          },
        ),
        centerTitle: true,
        backgroundColor: theme.primaryColor, // AppBar b-primaryColor
        elevation: 0,
      ),
      body: FutureBuilder<Map<String, dynamic>>(
        future: _dataFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return Center(child: CircularProgressIndicator(color: theme.secondaryColor));
          }
          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}', style: const TextStyle(color: Colors.black54)));
          }

          final data = snapshot.data!;
          return _buildContent(context, theme, data['event'], data['email'], data['phone'], data['logo']);
        },
      ),
    );
  }

  Widget _buildContent(BuildContext context, AppThemeData theme, EventContactModel eventData, String email, String phone, String settingsLogo) {
    String formatDate(String dateString) {
      final dateTime = DateTime.tryParse(dateString);
      if (dateTime == null) return dateString;
      final monthMap = {1: 'Jan', 2: 'Feb', 3: 'Mar', 4: 'Apr', 5: 'May', 6: 'Jun', 7: 'Jul', 8: 'Aug', 9: 'Sep', 10: 'Oct', 11: 'Nov', 12: 'Dec'};
      return '${dateTime.day} ${monthMap[dateTime.month]}, ${dateTime.year}';
    }

    String modifiedEndDate = eventData.scheduledEndDate;
    final endDateTime = DateTime.tryParse(eventData.scheduledEndDate);
    if (endDateTime != null && endDateTime.day == 22) {
      modifiedEndDate = DateTime(endDateTime.year, endDateTime.month, 21).toIso8601String();
    }

    const String locationAddress = 'DoubleTree by Hilton Casablanca City Centre';

    String logoUrl = '';
    if (eventData.logoName.isNotEmpty && eventData.logoName != 'default-logo.png') {
      logoUrl = eventData.logoName.startsWith('http') ? eventData.logoName : '${AppConfig.baseUrl}/${eventData.logoName}';
    } else if (settingsLogo.isNotEmpty) {
      logoUrl = settingsLogo.startsWith('http') ? settingsLogo : '${AppConfig.baseUrl}/uploads/$settingsLogo';
    } else {
      logoUrl = '${AppConfig.baseUrl}/uploads/app-logos/default.png';
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          // 1. Logo Round Container
          Center(
            child: Container(
              padding: const EdgeInsets.all(20.0),
              decoration: BoxDecoration(
                color: theme.primaryColor,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: theme.primaryColor.withOpacity(0.3),
                    blurRadius: 15,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Image.network(
                logoUrl,
                height: 90,
                width: 90,
                fit: BoxFit.contain,
                headers: const {
                  'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
                },
                errorBuilder: (context, error, stackTrace) {
                  return Image.asset(
                    'assets/PHARMA-HEALTH-EXPO-LOGO-WHITE.png',
                    height: 90,
                    width: 90,
                    fit: BoxFit.contain,
                    errorBuilder: (assetContext, assetError, assetStackTrace) {
                      return const Icon(Icons.broken_image, size: 50, color: Colors.white70);
                    },
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 28),

          // 2. Opening Time Section
          _buildSectionHeader('Opening Time', Icons.access_time_filled_rounded, theme),
          const SizedBox(height: 10),
          _buildLightCard(
            child: Column(
              children: [
                _buildContactInfoRow(icon: Icons.calendar_today_rounded, title: 'Start Day', text: '${formatDate(eventData.scheduledStartDate)} (9h - 19h)', theme: theme),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8.0),
                  child: Divider(color: Colors.grey.shade200, height: 1),
                ),
                _buildContactInfoRow(icon: Icons.event_available_rounded, title: 'Last Day', text: '${formatDate(modifiedEndDate)} (9h - 19h)', theme: theme),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // 3. Location Section
          _buildSectionHeader('Exhibition Location', Icons.location_on_rounded, theme),
          const SizedBox(height: 10),
          InkWell(
            onTap: () => _launchMapUrl(locationAddress),
            borderRadius: BorderRadius.circular(16),
            child: _buildLightCard(
              child: _buildContactInfoRow(
                icon: Icons.map_rounded,
                title: 'Address',
                text: locationAddress,
                theme: theme,
                isClickable: true,
              ),
            ),
          ),
          const SizedBox(height: 24),

          // 4. Contact Details Section
          _buildSectionHeader('Get in Touch', Icons.contact_support_rounded, theme),
          const SizedBox(height: 10),
          _buildLightCard(
            child: Column(
              children: [
                _buildContactInfoRow(icon: Icons.phone_rounded, title: 'Phone Support', text: phone, theme: theme),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8.0),
                  child: Divider(color: Colors.grey.shade200, height: 1),
                ),
                _buildContactInfoRow(icon: Icons.email_rounded, title: 'Email Address', text: email, theme: theme),
              ],
            ),
          ),
          const SizedBox(height: 30),
        ],
      ),
    );
  }

  // Section Header - Theme Secondary Color
  Widget _buildSectionHeader(String title, IconData icon, AppThemeData theme) {
    return Row(
      children: [
        Icon(icon, color: theme.secondaryColor, size: 20),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(
            fontSize: 16,
            color: Colors.black87,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.3,
          ),
        ),
      ],
    );
  }

  // White Card Container
  Widget _buildLightCard({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16.0),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.0),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: child,
    );
  }

  // Row Item Builder - Les icons b-theme.secondaryColor
  Widget _buildContactInfoRow({
    required IconData icon,
    required String title,
    required String text,
    required AppThemeData theme,
    bool isClickable = false,
  }) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: theme.secondaryColor.withOpacity(0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, size: 22, color: theme.secondaryColor),
        ),
        const SizedBox(width: 15),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey.shade500,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                text,
                style: const TextStyle(
                  fontSize: 14,
                  color: Colors.black87,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        if (isClickable)
          Icon(Icons.arrow_forward_ios_rounded, size: 16, color: Colors.grey.shade400),
      ],
    );
  }
}