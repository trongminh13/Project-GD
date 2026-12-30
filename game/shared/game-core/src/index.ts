export {
  createGameBridge,
  type BridgeWindowLike,
  type ExtraChannel,
  type GameBridge,
  type GameBridgeOptions,
  type GlobalCommandHandle,
  type LessonCompleteBase,
  type ParentMessageWindow,
  type StringMessageChannel,
} from './bridge';

export {
  bindLifecycle,
  type LifecycleBinding,
  type LifecycleDocumentLike,
  type LifecycleOptions,
  type LifecycleWindowLike,
} from './lifecycle';

export {
  createStorage,
  type GameStorage,
  type StorageBackend,
  type StorageKeyOptions,
} from './storage';

export { InputController, type InputCallbacks } from './input';
export { Easing, TweenManager, type EasingFn } from './tween';
export {
  createIntroMenu,
  type IntroMenuHandle,
  type IntroMenuItem,
  type IntroMenuOptions,
  type IntroMenuToggle,
} from './intro-menu';

export {
  createOrientationGate,
  createLogoIntro,
  createIntroSequence,
  type OrientationGate,
  type OrientationGateOptions,
  type LogoIntro,
  type LogoIntroOptions,
  type IntroSequence,
  type IntroSequenceOptions,
} from './intro-sequence';
