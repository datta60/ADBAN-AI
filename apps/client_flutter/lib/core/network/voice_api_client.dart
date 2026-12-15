import '../constants/app_constants.dart';
import 'auth_api_client.dart';

class VoiceCapabilitiesInfo {
  const VoiceCapabilitiesInfo({
    required this.providerMode,
    required this.supportedLanguages,
    required this.explicitUserConsentRequired,
    required this.continuousListeningDefault,
    required this.rawAudioUploadedToServer,
  });

  final String providerMode;
  final List<SupportedLanguage> supportedLanguages;
  final bool explicitUserConsentRequired;
  final bool continuousListeningDefault;
  final bool rawAudioUploadedToServer;

  factory VoiceCapabilitiesInfo.fromJson(Map<String, dynamic> json) {
    final privacy =
        (json['privacyGuarantees'] as Map<String, dynamic>?) ?? const {};
    final langs = (json['supportedLanguages'] as List<dynamic>? ?? const [])
        .map((code) => SupportedLanguage.fromCode(code as String?))
        .toList();
    return VoiceCapabilitiesInfo(
      providerMode: (json['providerMode'] as String?) ?? 'device_local',
      supportedLanguages: langs,
      explicitUserConsentRequired:
          (privacy['explicitUserConsentRequired'] as bool?) ?? true,
      continuousListeningDefault:
          (privacy['continuousListeningDefault'] as bool?) ?? false,
      rawAudioUploadedToServer:
          (privacy['rawAudioUploadedToServer'] as bool?) ?? false,
    );
  }
}

class VoiceApiClient {
  VoiceApiClient(this._authClient);

  final AuthApiClient _authClient;

  Future<VoiceCapabilitiesInfo> getCapabilities({
    SupportedLanguage language = SupportedLanguage.en,
  }) async {
    final data = await _authClient.authorizedGet(
      '/voice/capabilities',
      language: language,
    );
    return VoiceCapabilitiesInfo.fromJson(data);
  }
}
