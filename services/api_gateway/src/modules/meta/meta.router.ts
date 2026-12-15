import { Router } from 'express';
import { API_VERSION, BRAND, CURRENT_PHASE, SUPPORTED_LANGUAGES } from '../../core/constants';

export function createMetaRouter(): Router {
  const router = Router();

  router.get('/capabilities', (req, res) => {
    res.status(200).json({
      success: true,
      data: {
        brand: BRAND,
        phase: CURRENT_PHASE,
        apiVersion: API_VERSION,
        activeLanguage: req.language,
        supportedLanguages: [
          { code: 'en', name: 'English', nativeName: 'English' },
          {
            code: 'bn',
            name: 'Bangla',
            nativeName: 'বাংলা',
            notes: 'Bangladesh-first (bn-BD) with Banglish awareness',
          },
          { code: 'hi', name: 'Hindi', nativeName: 'हिन्दी' },
        ],
        allowedLanguageCodes: SUPPORTED_LANGUAGES,
        features: {
          uiFoundation: 'active',
          authentication: 'active_phase_2',
          aiChat: 'active_phase_3_mock',
          voiceConversation: 'stage_1_architecture_ready',
          personalMemory: 'planned_phase_5',
          desktopAutomation: 'planned_phase_8',
        },
      },
    });
  });

  return router;
}
