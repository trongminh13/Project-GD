import {
  createDefaultMissions,
  findSample,
  formatToolResult,
  type ConductivityLevel,
  type LabMission,
  type ReactionFxType,
  type SenseId,
  type ToolId,
} from './chemistry-data';

export type SelectableType = 'sample' | 'reagent';

export interface SelectionState {
  type: SelectableType;
  id: string;
}

export interface MissionOutcome {
  missionId: string;
  title: string;
  equation: string;
  /** Tất cả phương trình cần hiển thị trên thẻ tổng kết (NV5 có 2 bước). */
  equations: string[];
  phenomenon: string;
  scoreEarned: number;
  correct: boolean;
}

export interface PourResult {
  accepted: boolean;
  reason?: 'wrong_reagent' | 'already_added' | 'wrong_mode';
  pouredCount: number;
  needsHeat: boolean;
  completed?: MissionOutcome;
  fx?: ReactionFxType[];
  resultColor?: string;
}

export interface ToolTestResult {
  accepted: boolean;
  tool: ToolId;
  text: string;
  litmusColor?: 'đỏ' | 'xanh' | 'không đổi';
  phValue?: number;
  conductive?: boolean;
  readyToIdentify: boolean;
}

export interface IdentifyAttemptResult {
  accepted: boolean;
  correct: boolean;
  outcome?: MissionOutcome;
}

export class ChemistryStateMachine {
  private missions: LabMission[];
  private missionIndex = 0;
  private selected: SelectionState | null = null;
  private testedTools = new Set<ToolId>();
  private checkedSenses = new Set<SenseId>();
  private evidenceLog: string[] = [];
  private sampleInBeaker = false;
  private litmusFresh = true;
  private addedReagents = new Set<string>();
  private heatOn = false;
  private totalScore = 0;
  private hintsUsedInMission = 0;
  private missionCompleted = false;
  private sessionCompleted = false;
  private lessonReported = false;
  private startedAtMs: number;
  private outcomes: MissionOutcome[] = [];

  constructor(missions?: LabMission[], nowMs = Date.now()) {
    this.missions = missions ?? createDefaultMissions();
    this.startedAtMs = nowMs;
  }

  public getCurrentMission(): LabMission {
    return this.missions[Math.min(this.missionIndex, this.missions.length - 1)];
  }

  public getMissionIndex(): number {
    return this.missionIndex;
  }

  public getMissionCount(): number {
    return this.missions.length;
  }

  public getTotalScore(): number {
    return this.totalScore;
  }

  public getMaxTotalScore(): number {
    return this.missions.reduce((sum, m) => sum + m.maxScore, 0);
  }

  public getSelected(): SelectionState | null {
    return this.selected;
  }

  public getTestedTools(): ToolId[] {
    return Array.from(this.testedTools);
  }

  public getCheckedSenses(): SenseId[] {
    return Array.from(this.checkedSenses);
  }

  public getEvidenceCount(): number {
    return this.testedTools.size + this.checkedSenses.size;
  }

  public getEvidenceLog(): readonly string[] {
    return this.evidenceLog;
  }

  public hasSampleInBeaker(): boolean {
    return this.sampleInBeaker;
  }

  public pourSampleToBeaker(): boolean {
    const mission = this.getCurrentMission();
    if (mission.kind !== 'identify' || this.missionCompleted) return false;
    this.sampleInBeaker = true;
    return true;
  }

  public isLitmusFresh(): boolean {
    return this.litmusFresh;
  }

  public getConductivityLevel(): ConductivityLevel {
    const mission = this.getCurrentMission();
    if (mission.kind !== 'identify') return 'none';
    return findSample(mission.targetId).conductivity;
  }

  public canShowIdentifyChoices(): boolean {
    const mission = this.getCurrentMission();
    return (
      mission.kind === 'identify' &&
      !this.missionCompleted &&
      this.getEvidenceCount() >= 2
    );
  }

  public recordSense(sense: SenseId): { accepted: boolean; text: string } {
    const mission = this.getCurrentMission();
    if (mission.kind !== 'identify' || this.missionCompleted) {
      return { accepted: false, text: '' };
    }
    const sample = findSample(mission.targetId);
    const label = sense === 'observe' ? 'Quan sát' : 'Ngửi';
    const text = sense === 'observe' ? sample.observeText : sample.smellText;
    if (!this.checkedSenses.has(sense)) {
      this.checkedSenses.add(sense);
      this.evidenceLog.push(`${label}: ${text}`);
    }
    return { accepted: true, text: `${label}: ${text}` };
  }

  public getAddedReagents(): string[] {
    return Array.from(this.addedReagents);
  }

  public isHeatOn(): boolean {
    return this.heatOn;
  }

  public isMissionCompleted(): boolean {
    return this.missionCompleted;
  }

  public isSessionCompleted(): boolean {
    return this.sessionCompleted;
  }

  public getOutcomes(): readonly MissionOutcome[] {
    return this.outcomes;
  }

  public getDurationSeconds(nowMs = Date.now()): number {
    return Math.max(1, Math.round((nowMs - this.startedAtMs) / 1000));
  }

  public getStepProgress(): { current: number; total: number } {
    const mission = this.getCurrentMission();
    if (mission.kind === 'identify') {
      const done = mission.requiredTools.filter((t) => this.testedTools.has(t)).length;
      const bonus = this.missionCompleted ? 1 : 0;
      return { current: done + bonus, total: mission.requiredTools.length + 1 };
    }
    const reagentCount = this.addedReagents.size;
    const total = mission.reagents.length + (mission.needsHeat ? 1 : 0);
    const heatDone = mission.needsHeat && this.heatOn && this.missionCompleted ? 1 : 0;
    return { current: Math.min(total, reagentCount + heatDone), total };
  }

  public select(type: SelectableType, id: string): SelectionState {
    if (this.missionCompleted) return { type, id };
    this.selected = { type, id };
    return this.selected;
  }

  public clearSelection(): void {
    this.selected = null;
  }

  public useHint(): string {
    if (!this.missionCompleted) {
      this.hintsUsedInMission += 1;
    }
    return this.getCurrentMission().hint;
  }

  public applyToolToSelected(tool: ToolId): ToolTestResult {
    const mission = this.getCurrentMission();
    if (mission.kind !== 'identify' || !this.selected || this.selected.type !== 'sample') {
      return {
        accepted: false,
        tool,
        text: 'Hãy chạm vào lọ mẫu trước rồi chọn dụng cụ đo.',
        readyToIdentify: false,
      };
    }

    const sample = findSample(mission.targetId);
    const text = formatToolResult(sample, tool);
    if (tool === 'litmus') this.litmusFresh = false;
    if (!this.testedTools.has(tool)) {
      this.testedTools.add(tool);
      const label =
        tool === 'litmus' ? 'Giấy quỳ' : tool === 'ph' ? 'Đo pH' : 'Dẫn điện';
      this.evidenceLog.push(`${label}: ${text}`);
    }
    const ready = this.getEvidenceCount() >= 2;
    return {
      accepted: true,
      tool,
      text,
      litmusColor: tool === 'litmus' ? sample.litmus : undefined,
      phValue: tool === 'ph' ? sample.ph : undefined,
      conductive: tool === 'conductivity' ? sample.conductivity === 'high' : undefined,
      readyToIdentify: ready,
    };
  }

  public submitIdentification(candidateId: string): IdentifyAttemptResult {
    const mission = this.getCurrentMission();
    if (mission.kind !== 'identify' || this.missionCompleted) {
      return { accepted: false, correct: false };
    }

    const sample = findSample(mission.targetId);
    const correct = candidateId === mission.targetId;
    if (!correct) {
      this.hintsUsedInMission += 1;
      return { accepted: true, correct: false };
    }

    const penalty = Math.min(40, this.hintsUsedInMission * 15);
    const earned = Math.max(40, mission.maxScore - penalty);
    this.totalScore += earned;
    this.missionCompleted = true;
    const equation = `${sample.name} (${sample.formula})`;
    const outcome: MissionOutcome = {
      missionId: mission.id,
      title: mission.title,
      equation,
      equations: [equation],
      phenomenon: sample.explanation,
      scoreEarned: earned,
      correct: true,
    };
    this.outcomes.push(outcome);
    if (this.missionIndex >= this.missions.length - 1) {
      this.sessionCompleted = true;
    }
    return { accepted: true, correct: true, outcome };
  }

  public pourReagent(reagentId: string): PourResult {
    const mission = this.getCurrentMission();
    if (mission.kind !== 'reaction' || this.missionCompleted) {
      return {
        accepted: false,
        reason: 'wrong_mode',
        pouredCount: this.addedReagents.size,
        needsHeat: false,
      };
    }

    if (!mission.reagents.includes(reagentId)) {
      this.hintsUsedInMission += 1;
      return {
        accepted: false,
        reason: 'wrong_reagent',
        pouredCount: this.addedReagents.size,
        needsHeat: mission.needsHeat,
      };
    }

    if (this.addedReagents.has(reagentId)) {
      return {
        accepted: false,
        reason: 'already_added',
        pouredCount: this.addedReagents.size,
        needsHeat: mission.needsHeat,
      };
    }

    this.addedReagents.add(reagentId);
    this.selected = null;

    const allIn = mission.reagents.every((id) => this.addedReagents.has(id));
    if (allIn) {
      const reagentFx = mission.reagentFx ?? mission.fx;
      const reagentResultColor = mission.reagentResultColor ?? mission.resultColor;
      if (!mission.needsHeat) {
        const outcome = this.completeReactionMission(mission);
        return {
          accepted: true,
          pouredCount: this.addedReagents.size,
          needsHeat: false,
          completed: outcome,
          fx: reagentFx,
          resultColor: reagentResultColor,
        };
      }
      // NV5: rót đủ CuSO₄ + NaOH → kết tủa xanh Cu(OH)₂↓ xuất hiện ngay trước khi đun.
      return {
        accepted: true,
        pouredCount: this.addedReagents.size,
        needsHeat: true,
        fx: reagentFx,
        resultColor: reagentResultColor,
      };
    }

    return {
      accepted: true,
      pouredCount: this.addedReagents.size,
      needsHeat: false,
    };
  }

  public toggleHeat(): { heatOn: boolean; completed?: MissionOutcome; fx?: ReactionFxType[]; resultColor?: string } {
    this.heatOn = !this.heatOn;
    const mission = this.getCurrentMission();
    if (
      mission.kind === 'reaction' &&
      !this.missionCompleted &&
      this.heatOn &&
      mission.needsHeat &&
      mission.reagents.every((id) => this.addedReagents.has(id))
    ) {
      const completed = this.completeReactionMission(mission, true);
      return {
        heatOn: true,
        completed,
        fx: mission.heatFx ?? mission.fx,
        resultColor: mission.heatedResultColor ?? mission.resultColor,
      };
    }
    return { heatOn: this.heatOn };
  }

  private completeReactionMission(
    mission: Extract<LabMission, { kind: 'reaction' }>,
    heated = false
  ): MissionOutcome {
    const penalty = Math.min(40, this.hintsUsedInMission * 15);
    const earned = Math.max(50, mission.maxScore - penalty);
    this.totalScore += earned;
    this.missionCompleted = true;
    const equations =
      heated && mission.heatEquation
        ? [mission.equation, mission.heatEquation]
        : [mission.equation];
    const outcome: MissionOutcome = {
      missionId: mission.id,
      title: mission.title,
      equation: mission.equation,
      equations,
      phenomenon:
        heated && mission.heatPhenomenon ? mission.heatPhenomenon : mission.phenomenon,
      scoreEarned: earned,
      correct: true,
    };
    this.outcomes.push(outcome);
    if (this.missionIndex >= this.missions.length - 1) {
      this.sessionCompleted = true;
    }
    return outcome;
  }

  public nextMission(): boolean {
    if (this.missionIndex >= this.missions.length - 1) {
      this.sessionCompleted = true;
      return false;
    }
    this.missionIndex += 1;
    this.resetCurrentMissionState();
    return true;
  }

  /** Chuyển thẳng tới nhiệm vụ theo chỉ số (0-based) từ menu chọn bài. */
  public goToMission(index: number): boolean {
    if (!Number.isInteger(index) || index < 0 || index >= this.missions.length) {
      return false;
    }
    this.missionIndex = index;
    this.sessionCompleted = false;
    this.resetCurrentMissionState();
    return true;
  }

  public resetCurrentMission(): void {
    this.resetCurrentMissionState();
  }

  public resetSession(nowMs = Date.now()): void {
    this.missionIndex = 0;
    this.totalScore = 0;
    this.sessionCompleted = false;
    this.lessonReported = false;
    this.outcomes = [];
    this.startedAtMs = nowMs;
    this.resetCurrentMissionState();
  }

  /** Đảm bảo mỗi lượt hoàn thành chỉ gửi lessonComplete đúng 1 lần */
  public markLessonReported(): boolean {
    if (this.lessonReported) return false;
    this.lessonReported = true;
    return true;
  }

  private resetCurrentMissionState(): void {
    this.selected = null;
    this.testedTools.clear();
    this.checkedSenses.clear();
    this.evidenceLog = [];
    this.sampleInBeaker = false;
    this.litmusFresh = true;
    this.addedReagents.clear();
    this.heatOn = false;
    this.hintsUsedInMission = 0;
    this.missionCompleted = false;
  }
}
