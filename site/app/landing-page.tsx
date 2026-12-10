"use client";

import { useEffect, useState } from "react";
import Image from "next/image";
import { releasePresentation } from "../lib/release-copy.mjs";

const repositoryURL = "https://github.com/GGULBAE/easy-switch";
const siteBasePath = process.env.NEXT_PUBLIC_SITE_BASE_PATH ?? "";
const publicAssetPath = (path: string) => `${siteBasePath}${path}`;

const content = {
  en: {
    languageName: "English",
    switchLabel: "Language",
    skipLabel: "Skip to content",
    homeLabel: "Easy Switch home",
    nav: [
      ["How it works", "flow"],
      ["Gallery", "gallery"],
      ["Support", "support"],
      ["Privacy", "privacy"],
      ["FAQ", "faq"],
    ],
    title: "Easy Switch",
    summary: "Switch your Mac settings whenever you need to. Save your settings as profiles and apply them from the menu bar.",
    trustNote: "Profiles stay on your Mac. No account or cloud sync.",
    github: "Easy Switch on GitHub",
    heroAlt: "Example menu bar showing the profile matching the current Mac and other saved profiles",
    scopeTitle: "Sound and keyboard",
    scopeItems: [
      "Output device, volume, and mute",
      "Input device and volume",
      "Key repeat speed and repeat delay",
    ],
    scopeNote: "Seven settings in this beta. Display and network settings are outside its scope. Profiles never switch automatically.",
    proof: "Example profiles · v0.1.0 candidate",
    flowTitle: "Switch between home and work",
    flowSummary: "Use speakers at home and a headset microphone at work. Save a profile for each desk with its own volume and key repeat settings.",
    steps: [
      {
        number: "01",
        title: "Save current settings",
        body: "Create a profile from the sound and keyboard settings your Mac can read.",
      },
      {
        number: "02",
        title: "Edit the profile",
        body: "Name the profile and choose the settings it should change.",
      },
      {
        number: "03",
        title: "Review and apply",
        body: "Check the preview, then confirm with Apply Profile or Apply Available Settings.",
      },
    ],
    galleryTitle: "A look at the app",
    gallerySummary: "In the v0.1.0 candidate, save your settings and pick which ones to apply. These screens show example profiles.",
    galleryItems: [
      {
        title: "Edit a profile",
        body: "Choose the settings to keep for this desk.",
        image: "/gallery/beta-profile-editor.png",
        alt: "Profile editor showing output device, volume, and key repeat speed",
        width: 1560,
        height: 1120,
      },
      {
        title: "Review before applying",
        body: "See what will change. If a saved audio device is disconnected, pick a connected device for this apply.",
        image: "/gallery/beta-apply-review.png",
        alt: "Apply preview with checkboxes and before-and-after output values",
        width: 1240,
        height: 880,
      },
    ],
    supportTitle: "What’s been tested",
    supportSummary:
      "Sound settings were read on an Apple Silicon Mac. The current verification uses simulated tests for changing or restoring settings and for reading keyboard repeat settings.",
    capabilities: [
      {
        name: "Sound",
        items: "Speakers, microphones, volume, and output mute. Selecting a microphone does not record audio.",
        evidence: "Read on a Mac. Apply and restore checked in simulated tests.",
      },
      {
        name: "Keyboard",
        items: "Key repeat speed and repeat delay. Keyboard brightness is legacy profile data only and is never captured or applied.",
        evidence: "Experimental. Reading, applying, and restoring checked in simulated tests.",
      },
    ],
    safetyTitle: "Review changes before applying",
    safetyBody:
      "The app checks your Mac again just before applying. If the settings have changed since the preview, you’ll see an updated review first.",
    safetyPoints: [
      "Only the settings you select for this apply can change.",
      "After a serious failure, the app tries to restore changes already made.",
      "The result shows what changed, what was skipped, and what could be restored.",
    ],
    privacyTitle: "Profiles stay on your Mac",
    privacyCards: [
      ["Local storage", "No account, cloud sync, automatic updater, ads, or usage tracking."],
      ["Saving current settings", "The app does not request Location, microphone, or Input Monitoring access."],
      ["Review before sharing", "Exports can contain device labels, stable identifiers, and dormant legacy data. Review and redact them before sharing."],
    ],
    hostingNote:
      "This project code sets no cookies and contains no project analytics or client-side tracking. Its hosting provider still processes requests and may retain aggregate operational metrics.",
    installSteps: [
      "Download the unsigned DMG and checksum from the canonical GitHub Release.",
      "Verify SHA-256, open the DMG, and drag Easy Switch to Applications.",
      "After the first blocked launch, use Privacy & Security → Open Anyway once. Never disable Gatekeeper.",
    ],
    faqTitle: "Frequently asked questions",
    faqs: [
      ["Is the app free?", "Yes. Easy Switch is free. You can support development through GitHub Sponsors."],
      ["Can profiles switch automatically?", "You start each apply from the menu bar and confirm the changes in the preview."],
      ["Which settings can a profile save?", "Output device, output volume, output mute, input device, input volume, key repeat speed, and repeat delay. Display, keyboard brightness, pointer, scrolling, function-key, and Network settings are not current features."],
      ["Why is keyboard brightness missing?", "Keyboard brightness is preserved only as dormant legacy profile data. The app never captures, edits, or applies it."],
      ["Why are Display settings missing?", "Display values can remain in older profile JSON for compatibility, but the app never captures, edits, or applies them."],
      ["Is Intel supported?", "Not in the initial beta. The build contains an x86_64 slice, but physical Intel install and runtime verification are still missing."],
    ],
    contributeTitle: "Help and support",
    sponsor: "Support development on GitHub Sponsors",
    contribute: "Contributing guide",
    security: "Security reporting",
    userGuide: "User guide",
    userGuidePath: "docs/guides/USER-GUIDE.md",
    supportMatrix: "Support matrix",
    supportHelp: "Support",
    privacyPolicy: "Privacy policy",
    source: "Source",
    license: "MIT License",
  },
  ko: {
    languageName: "한국어",
    switchLabel: "언어",
    skipLabel: "본문으로 건너뛰기",
    homeLabel: "Easy Switch 홈",
    nav: [
      ["사용 방법", "flow"],
      ["화면 보기", "gallery"],
      ["지원 범위", "support"],
      ["개인정보", "privacy"],
      ["자주 묻는 질문", "faq"],
    ],
    title: "Easy Switch",
    summary: "필요할 때 Mac 설정을 쉽게 바꾸세요. 자주 쓰는 설정을 프로필로 저장하고 메뉴 막대에서 골라 적용할 수 있어요.",
    trustNote: "프로필은 Mac에 저장돼요. 계정이나 클라우드 동기화가 필요 없어요.",
    github: "GitHub에서 Easy Switch 보기",
    heroAlt: "현재 Mac과 일치하는 프로필과 다른 저장 프로필을 보여 주는 예시 메뉴 막대",
    scopeTitle: "사운드와 키보드",
    scopeItems: [
      "출력 기기, 음량, 음소거",
      "입력 기기와 음량",
      "키 반복 속도와 반복 지연 시간",
    ],
    scopeNote: "베타에서 저장할 수 있는 설정은 일곱 가지예요. 디스플레이와 네트워크는 지원 범위 밖이에요. 프로필은 직접 적용해요.",
    proof: "예시 프로필 · v0.1.0 후보",
    flowTitle: "집과 회사에서 같은 Mac을 쓸 때",
    flowSummary: "집에서는 스피커, 회사에서는 헤드셋을 쓰나요? 음량과 키 반복 설정도 책상마다 따로 저장해 둘 수 있어요.",
    steps: [
      {
        number: "01",
        title: "현재 설정 저장",
        body: "Mac에서 읽을 수 있는 사운드와 키보드 설정으로 새 프로필을 만들어요.",
      },
      {
        number: "02",
        title: "프로필 편집",
        body: "이름을 붙이고 이 프로필로 바꿀 항목을 골라요.",
      },
      {
        number: "03",
        title: "확인하고 적용",
        body: "미리보기에서 바뀔 항목을 확인한 뒤 적용을 눌러요.",
      },
    ],
    galleryTitle: "앱 화면 미리보기",
    gallerySummary: "v0.1.0 후보의 예시 프로필이에요. 설정을 저장하고 이번에 바꿀 항목만 골라 적용할 수 있어요.",
    galleryItems: [
      {
        title: "프로필 편집",
        body: "이 책상에서 쓸 기기와 음량, 키 반복 설정을 골라 저장해요.",
        image: "/gallery/beta-profile-editor.png",
        alt: "출력 기기, 음량, 키 반복 속도가 표시된 프로필 편집 화면",
        width: 1560,
        height: 1120,
      },
      {
        title: "적용 전 확인",
        body: "바뀔 항목을 비교해요. 저장한 오디오 기기가 연결되어 있지 않으면 이번에만 쓸 기기를 고를 수 있어요.",
        image: "/gallery/beta-apply-review.png",
        alt: "체크박스와 변경 전후 출력 값이 표시된 적용 검토 화면",
        width: 1240,
        height: 880,
      },
    ],
    supportTitle: "어디까지 확인했나요?",
    supportSummary:
      "사운드 설정은 실제 Apple Silicon Mac에서 읽어 봤어요. 현재 검증에서는 설정 변경과 복원, 키 반복 설정 읽기를 모의 테스트로 확인했어요.",
    capabilities: [
      {
        name: "사운드",
        items: "스피커와 마이크, 음량과 출력 음소거를 다뤄요. 마이크를 선택해도 녹음은 시작되지 않아요.",
        evidence: "실제 Mac에서 읽기 확인. 적용과 복원은 모의 테스트.",
      },
      {
        name: "키보드",
        items: "키 반복 속도와 반복 지연 시간. 키보드 밝기는 이전 프로필 호환 데이터로만 보존하며 캡처하거나 적용하지 않습니다.",
        evidence: "실험 기능. 읽기, 적용, 복원은 모의 테스트.",
      },
    ],
    safetyTitle: "적용 전에 변경 내용 확인",
    safetyBody:
      "앱은 적용 직전에 현재 설정을 다시 확인해요. 미리보기를 본 뒤 설정이 달라졌으면 새 변경 내용을 먼저 보여줘요.",
    safetyPoints: [
      "이번에 선택한 항목만 바꿔요.",
      "계속 적용할 수 없는 오류가 나면 이미 바꾼 설정을 되돌려 봐요.",
      "결과에서 바꾼 항목, 건너뛴 항목, 복원된 항목을 확인해요.",
    ],
    privacyTitle: "Mac에 보관하는 프로필",
    privacyCards: [
      ["Mac에 저장", "계정, 클라우드 동기화, 자동 업데이트, 광고, 이용 기록 수집이 없어요."],
      ["현재 설정을 저장할 때", "위치, 마이크, 입력 모니터링 권한을 요청하지 않아요."],
      ["공유 전 파일 확인", "내보낸 파일에는 기기 이름과 식별자, 이전 프로필 데이터가 들어 있을 수 있어요. 공유 전에 확인해 주세요."],
    ],
    hostingNote:
      "이 프로젝트 코드는 쿠키, 프로젝트 분석, 클라이언트 추적을 넣지 않습니다. 다만 호스팅 제공자는 요청을 처리하고 집계된 운영 지표를 보관할 수 있습니다.",
    installSteps: [
      "공식 GitHub 릴리스에서 미서명 DMG와 체크섬을 내려받습니다.",
      "SHA-256을 확인하고 DMG를 연 뒤 앱을 응용 프로그램으로 옮깁니다.",
      "최초 실행이 차단되면 개인정보 보호 및 보안 → 그래도 열기를 한 번 사용합니다. Gatekeeper는 끄지 마세요.",
    ],
    faqTitle: "자주 묻는 질문",
    faqs: [
      ["앱은 무료인가요?", "네. Easy Switch는 무료입니다. GitHub Sponsors에서 자율적으로 개발을 후원할 수 있습니다."],
      ["프로필은 어떻게 전환하나요?", "메뉴 막대에서 프로필을 열고 미리보기에서 변경 내용을 확인한 뒤 직접 적용해요."],
      ["프로필에 어떤 설정을 저장하나요?", "출력 기기, 출력 음량, 출력 소리 끔, 입력 기기, 입력 음량, 키 반복 속도, 반복 지연 시간입니다. 디스플레이·키보드 밝기·포인터·스크롤·기능 키·네트워크 설정은 현재 기능이 아닙니다."],
      ["키보드 밝기가 보이지 않는 이유는 무엇인가요?", "키보드 밝기는 이전 프로필 호환 데이터로만 비활성 보존합니다. 앱은 이를 캡처·편집·적용하지 않습니다."],
      ["디스플레이 설정이 보이지 않는 이유는 무엇인가요?", "이전 프로필 JSON의 디스플레이 값은 호환성을 위해 남을 수 있지만 앱은 이를 캡처·편집·적용하지 않습니다."],
      ["Intel Mac도 지원하나요?", "초기 베타에서는 지원하지 않습니다. x86_64 빌드는 포함하지만 실제 Intel 설치·실행 검증이 없습니다."],
    ],
    contributeTitle: "도움말과 후원",
    sponsor: "GitHub Sponsors로 개발 후원하기",
    contribute: "기여 가이드",
    security: "보안 신고",
    userGuide: "사용 가이드",
    userGuidePath: "docs/guides/USER-GUIDE.ko.md",
    supportMatrix: "지원표",
    supportHelp: "일반 지원",
    privacyPolicy: "개인정보 처리방침",
    source: "소스",
    license: "MIT 라이선스",
  },
} as const;

type Language = keyof typeof content;

export function LandingPage({ releaseURL }: { releaseURL: string | null }) {
  const [language, setLanguage] = useState<Language>("en");
  const text = content[language];
  const release = releasePresentation(language, releaseURL !== null);

  useEffect(() => {
    document.documentElement.lang = language;
  }, [language]);

  return (
    <div className="site-shell" lang={language}>
      <a className="skip-link" href="#main-content">
        {text.skipLabel}
      </a>
      <header className="site-header">
        <a className="brand" href="#top" aria-label={text.homeLabel}>
          <Image src={publicAssetPath("/brand-mark.svg")} alt="" width={30} height={30} unoptimized />
          <span>Easy Switch</span>
        </a>
        <nav className="primary-nav" aria-label={language === "en" ? "Primary" : "주요 메뉴"}>
          {text.nav.map(([label, target]) => (
            <a key={target} href={`#${target}`}>
              {label}
            </a>
          ))}
        </nav>
        <div className="language-switch" role="group" aria-label={text.switchLabel}>
          {(["en", "ko"] as const).map((key) => (
            <button
              key={key}
              type="button"
              lang={key}
              aria-pressed={language === key}
              onClick={() => setLanguage(key)}
            >
              {key === "en" ? "EN" : "한국어"}
            </button>
          ))}
        </div>
      </header>

      <main id="main-content" tabIndex={-1}>
        <section className="hero section-wrap" id="top">
          <div className="hero-copy">
            <p className="eyebrow">{release.eyebrow}</p>
            <h1>{text.title}</h1>
            <p className="hero-summary">{text.summary}</p>
            <div className="hero-actions">
              {releaseURL ? (
                <a className="primary-action" href={releaseURL}>
                  {release.actionLabel}
                </a>
              ) : (
                <span className="release-status">
                  {release.actionLabel}
                </span>
              )}
              <a className={releaseURL ? "secondary-action" : "primary-action"} href={repositoryURL}>
                {text.github}
              </a>
            </div>
            <p className="trust-note">{text.trustNote}</p>
          </div>
          <div className="product-stage" aria-label={language === "en" ? "Current product scope" : "현재 제품 범위"}>
            <div className="stage-glow" />
            <figure className="current-capture">
              <Image
                src={publicAssetPath("/gallery/beta-menu-bar.png")}
                alt={text.heroAlt}
                width={736}
                height={1100}
                priority
                unoptimized
              />
              <figcaption className="proof-note">{text.proof}</figcaption>
            </figure>
            <article className="scope-card">
              <h2>{text.scopeTitle}</h2>
              <ul>
                {text.scopeItems.map((item) => (
                  <li key={item}>{item}</li>
                ))}
              </ul>
              <p className="scope-note">{text.scopeNote}</p>
            </article>
          </div>
        </section>

        <section className="flow-section section-wrap" id="flow">
          <div className="section-heading">
            <h2>{text.flowTitle}</h2>
            <p>{text.flowSummary}</p>
          </div>
          <ol className="flow-grid" role="list">
            {text.steps.map((step) => (
              <li className="flow-card" key={step.number}>
                <span className="step-number" aria-hidden="true">{step.number}</span>
                <h3>{step.title}</h3>
                <p>{step.body}</p>
              </li>
            ))}
          </ol>
        </section>

        <section className="gallery-section" id="gallery" aria-labelledby="gallery-title">
          <div className="section-wrap">
            <div className="section-heading">
              <h2 id="gallery-title">{text.galleryTitle}</h2>
              <p>{text.gallerySummary}</p>
            </div>

            <div className="gallery-grid">
              {text.galleryItems.map((item) => (
                <figure className="gallery-card" key={item.image}>
                  <div className="gallery-frame">
                    <Image
                      src={publicAssetPath(item.image)}
                      alt={item.alt}
                      width={item.width}
                      height={item.height}
                      unoptimized
                    />
                  </div>
                  <figcaption>
                    <h3>{item.title}</h3>
                    <p>{item.body}</p>
                  </figcaption>
                </figure>
              ))}
            </div>
          </div>
        </section>

        <section className="support-section" id="support">
          <div className="section-wrap">
            <div className="section-heading light-heading">
              <h2>{text.supportTitle}</h2>
              <p>{text.supportSummary}</p>
            </div>
            <div className="capability-grid">
              {text.capabilities.map((capability) => (
                <article className="capability-card" key={capability.name}>
                  <h3>{capability.name}</h3>
                  <p>{capability.items}</p>
                  <span>{capability.evidence}</span>
                </article>
              ))}
            </div>
            <p className="support-note">{release.supportNote}</p>
          </div>
        </section>

        <section className="safety-section section-wrap">
          <div className="safety-copy">
            <h2>{text.safetyTitle}</h2>
            <p>{text.safetyBody}</p>
          </div>
          <ul className="check-list">
            {text.safetyPoints.map((point) => (
              <li key={point}>{point}</li>
            ))}
          </ul>
        </section>

        <section className="privacy-section" id="privacy">
          <div className="section-wrap">
            <div className="section-heading">
              <h2>{text.privacyTitle}</h2>
            </div>
            <div className="privacy-grid">
              {text.privacyCards.map(([title, body]) => (
                <article key={title}>
                  <h3>{title}</h3>
                  <p>{body}</p>
                </article>
              ))}
            </div>
            <p className="privacy-note">{text.hostingNote}</p>
          </div>
        </section>

        <section className="install-section section-wrap">
          <div className="install-copy">
            <h2>{release.installTitle}</h2>
            <p>{release.installBody}</p>
            {releaseURL ? (
              <ol>
                {text.installSteps.map((step) => (
                  <li key={step}>{step}</li>
                ))}
              </ol>
            ) : null}
          </div>
        </section>

        <section className="faq-section section-wrap" id="faq">
          <div className="section-heading faq-heading">
            <h2>{text.faqTitle}</h2>
          </div>
          <div className="faq-list">
            {text.faqs.map(([question, answer]) => (
              <details key={question}>
                <summary>{question}</summary>
                <p>{answer}</p>
              </details>
            ))}
          </div>
        </section>

        <section className="contribute-section">
          <div className="section-wrap contribute-inner">
            <div>
              <h2>{text.contributeTitle}</h2>
              <p>{release.contributeBody}</p>
            </div>
            <div className="contribute-links">
              <a href={`${repositoryURL}/blob/master/CONTRIBUTING.md`}>{text.contribute}</a>
              <a href={`${repositoryURL}/security/policy`}>{text.security}</a>
              <a href={`${repositoryURL}/blob/master/${text.userGuidePath}`}>{text.userGuide}</a>
              <a href={`${repositoryURL}/blob/master/docs/SUPPORT-MATRIX.md`}>{text.supportMatrix}</a>
              <a href={`${repositoryURL}/blob/master/SUPPORT.md`}>{text.supportHelp}</a>
              <a href={`${repositoryURL}/blob/master/docs/PRIVACY.md`}>{text.privacyPolicy}</a>
              <a href="https://github.com/sponsors/GGULBAE">{text.sponsor}</a>
            </div>
          </div>
        </section>
      </main>

      <footer className="site-footer section-wrap">
        <div className="brand footer-brand">
          <Image src={publicAssetPath("/brand-mark.svg")} alt="" width={26} height={26} unoptimized />
          <span>Easy Switch</span>
        </div>
        <div>
          <a href={repositoryURL}>{text.source}</a>
          <a href={`${repositoryURL}/blob/master/LICENSE`}>{text.license}</a>
        </div>
      </footer>
    </div>
  );
}
