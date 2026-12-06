import { AppError } from "../errors";

export type Operation = {
  id: string;
  titleKey: string;
  successMessageKey?: string;
  successTitleKey?: string;
  steps: OperationStep[];
};

export type OperationStep = {
  id: string;
  titleKey: string;
};

export type OperationState = {
  current: Operation;
  completed: string[];
  started: string[];
  failed: {
    stepId: string;
    extraDetails: AppError;
  }[];
  /// How much of each running step is done, from 0 to 1, when it says.
  progress: { [stepId: string]: number };
  /// Whether the operation's command has answered, which ends it.
  answered: boolean;
};

/// The operation once its command has answered that it went through: every
/// step done. Its command's answer ends an operation, never its events
/// alone: a Mac hands the window each event by its main thread, and the
/// answer another way, so the last events can come after it, once the
/// window has stopped listening, and never show (run 47623246450, a failed
/// download the dialog never said, nor offered to close).
export const succeeded = (state: OperationState): OperationState => {
  const steps = state.current.steps.map((step) => step.id);
  return { ...state, answered: true, started: steps, completed: steps };
};

/// The operation once its command has answered ERROR: if no event has said
/// which step failed, the one under way did, or, if none is under way yet,
/// the first not done.
export const failedWith = (
  state: OperationState,
  error: AppError,
): OperationState => {
  if (state.failed.length > 0) return { ...state, answered: true };
  const steps = state.current.steps.map((step) => step.id);
  const notDone = (id: string) => !state.completed.includes(id);
  const underWay = state.started.filter(notDone);
  const stepId =
    underWay[underWay.length - 1] ??
    steps.find(notDone) ??
    steps[steps.length - 1];
  return {
    ...state,
    answered: true,
    started: state.started.includes(stepId)
      ? state.started
      : [...state.started, stepId],
    failed: [{ stepId, extraDetails: error }],
  };
};

type OperationInfoUpdate = {
  updateType: "started" | "finished";
  stepId: string;
};

type OperationProgressUpdate = {
  updateType: "progress";
  stepId: string;
  progress: number;
};

type OperationFailedUpdate = {
  updateType: "failed";
  stepId: string;
  extraDetails: AppError;
};

export type OperationUpdate =
  | OperationInfoUpdate
  | OperationProgressUpdate
  | OperationFailedUpdate;

export const installCartoucheOperation: Operation = {
  id: "install_cartouche",
  titleKey: "operations.install_title",
  successTitleKey: "operations.install_success_title",
  successMessageKey: "operations.install_success_message",
  steps: [
    {
      id: "download",
      titleKey: "operations.install_step_download",
    },
    {
      id: "install",
      titleKey: "operations.install_step_install",
    },
    {
      id: "pairing",
      titleKey: "operations.install_step_pairing",
    },
  ],
};

export const installCartoucheFromFileOperation: Operation = {
  ...installCartoucheOperation,
  steps: [
    {
      id: "download",
      titleKey: "operations.install_step_check",
    },
    ...installCartoucheOperation.steps.slice(1),
  ],
};

export const importedInstallCartoucheOperation: Operation = {
  ...installCartoucheOperation,
  successMessageKey: "signing.success_message",
  steps: installCartoucheOperation.steps.map(step => ({
    ...step,
    titleKey: step.id === "install" ? "signing.step_install"
      : step.id === "pairing" ? "signing.step_handoff" : step.titleKey,
  })),
};

export const importedInstallCartoucheFromFileOperation: Operation = {
  ...importedInstallCartoucheOperation,
  steps: [{ id: "download", titleKey: "operations.install_step_check" },
    ...importedInstallCartoucheOperation.steps.slice(1)],
};

export const placeCartouchePairingOperation: Operation = {
  id: "place_cartouche_pairing",
  titleKey: "operations.pairing_title",
  successTitleKey: "operations.pairing_success_title",
  successMessageKey: "operations.pairing_success_message",
  steps: [
    {
      id: "pairing",
      titleKey: "operations.install_step_pairing",
    },
  ],
};
