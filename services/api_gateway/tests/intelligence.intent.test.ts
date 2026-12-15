import { describe, expect, it } from 'vitest';
import { RuleBasedIntentDetector } from '../src/modules/intelligence/intent.detector';

describe('Phase 6 Stage 1 — RuleBasedIntentDetector', () => {
  const detector = new RuleBasedIntentDetector();

  it('classifies all 6 intents accurately in English', () => {
    expect(detector.detect({ text: 'How does MongoDB TTL indexing work?' }).intent).toBe(
      'question',
    );
    expect(detector.detect({ text: 'I prefer concise technical explanations.' }).intent).toBe(
      'preference_statement',
    );
    expect(
      detector.detect({ text: 'Help me plan a 4-week roadmap for ADBAN AI.' }).intent,
    ).toBe('planning_or_goal');
    expect(
      detector.detect({ text: 'Remind me to deploy the backend at 6 PM.' }).intent,
    ).toBe('task_or_reminder');
    expect(
      detector.detect({ text: 'What do you remember about my current project?' }).intent,
    ).toBe('memory_management');
    expect(detector.detect({ text: 'Hello ADBAN, good morning!' }).intent).toBe(
      'greeting_or_casual',
    );
  });

  it('detects English, Bangla script, Banglish, and Hindi registers accurately', () => {
    const en = detector.detect({ text: 'I work as a software engineer.' });
    expect(en.register).toBe('en');
    expect(en.isMixedLanguage).toBe(false);
    expect(en.intent).toBe('preference_statement');

    const bn = detector.detect({ text: 'আমি বাংলায় সংক্ষিপ্ত উত্তর পছন্দ করি।' });
    expect(bn.register).toBe('bn_script');
    expect(bn.intent).toBe('preference_statement');

    const banglish = detector.detect({
      text: 'ajke amar project niye plan korbo.',
      preferredLanguage: 'bn',
    });
    expect(banglish.register).toBe('banglish');
    expect(banglish.intent).toBe('planning_or_goal');

    const hi = detector.detect({ text: 'मुझे हिंदी में संक्षिप्त उत्तर पसंद है।' });
    expect(hi.register).toBe('hi');
    expect(hi.intent).toBe('preference_statement');
  });

  it('handles mixed-language sentences safely', () => {
    const bnMixed = detector.detect({
      text: 'আমার Flutter project-এর জন্য roadmap বানিয়ে দাও।',
    });
    expect(bnMixed.register).toBe('bn_script');
    expect(bnMixed.isMixedLanguage).toBe(true);
    expect(bnMixed.intent).toBe('planning_or_goal');

    const banglishMixed = detector.detect({
      text: 'ami Flutter architecture niye ekta reminder dao please',
      preferredLanguage: 'bn',
    });
    expect(banglishMixed.register).toBe('banglish');
    expect(banglishMixed.isMixedLanguage).toBe(true);
    expect(banglishMixed.intent).toBe('task_or_reminder');

    const hiMixed = detector.detect({
      text: 'मेरा backend server कैसे deploy करना है?',
    });
    expect(hiMixed.register).toBe('hi');
    expect(hiMixed.isMixedLanguage).toBe(true);
    expect(hiMixed.intent).toBe('question');
  });

  it('handles empty, ambiguous, and false-positive inputs safely', () => {
    const empty = detector.detect({ text: '   ', preferredLanguage: 'bn' });
    expect(empty.intent).toBe('greeting_or_casual');
    expect(empty.confidence).toBeLessThanOrEqual(0.25);
    expect(empty.register).toBe('bn_script');

    const ambiguous = detector.detect({ text: 'Thursday afternoon maybe.' });
    expect(ambiguous.intent).toBe('greeting_or_casual');
    expect(ambiguous.confidence).toBeLessThan(0.5);

    // False positive check: "Do I like..." is a question, NOT a preference_statement
    const questionNotPref = detector.detect({ text: 'Do I like dark mode?' });
    expect(questionNotPref.intent).toBe('question');

    // "Do you like..." is also a question, NOT a preference_statement
    const askAiPref = detector.detect({ text: 'Do you like coffee?' });
    expect(askAiPref.intent).toBe('question');
  });
});
