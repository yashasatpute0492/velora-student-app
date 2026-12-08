import { useEffect, useMemo, useState } from 'react';
import { Loader2, Sparkles } from 'lucide-react';
import { AppDataProvider, useAppData } from './context/AppDataContext';
import { useFocusTimer } from './hooks/useFocusTimer';
import { useNotifications } from './hooks/useNotifications';
import { getDueWithin24hAssignments, getOverdueAssignments } from './lib/dateUtils';
import { attachInteractive3D } from './lib/interactive3d';
import { buildSubjectChoices, PRESET_SUBJECT_CHOICES } from './lib/subjects';
import type { NavTab } from './types';
import { AppShell } from './components/AppShell';
import { AssignmentsView } from './components/AssignmentsView';
import { AuthScreen } from './components/AuthScreen';
import { DashboardView } from './components/DashboardView';
import { ErrorBoundary } from './components/ErrorBoundary';
import { FocusRoutineView } from './components/FocusRoutineView';
import { NotesSyllabusView } from './components/NotesSyllabusView';
import { OpportunitiesView } from './components/OpportunitiesView';
import { ScheduleTestsView } from './components/ScheduleTestsView';

function VeloraWorkspace() {
  const {
    authMode,
    isAuthLoading,
    isDataLoading,
    isRecoveryMode,
    profile,
    assignments,
    schedules,
    tests,
    notes,
    logFocusSession,
  } = useAppData();

  const [activeTab, setActiveTab] = useState<NavTab>('dashboard');
  const [noteSubjectFilter, setNoteSubjectFilter] = useState<string | undefined>(undefined);
  const [noteTestFilter, setNoteTestFilter] = useState<string | undefined>(undefined);

  const isSignedInOrDemo = authMode !== 'signed-out' && !isRecoveryMode;

  const notifications = useNotifications(assignments, isSignedInOrDemo);

  const timer = useFocusTimer({
    focusMinutes: profile?.focus_duration_min ?? 25,
    breakMinutes: profile?.break_duration_min ?? 5,
    onSessionComplete: (mode, durationMinutes, subject) => {
      logFocusSession(mode, durationMinutes, subject);
    },
    onNotify: (title, body) => {
      notifications.sendBrowserNotification(title, body, 'velora-timer');
    },
  });

  const fixedSevenSubjects = useMemo(() => [...PRESET_SUBJECT_CHOICES], []);

  const subjects = useMemo(
    () => buildSubjectChoices(assignments, schedules, tests, notes),
    [assignments, schedules, tests, notes]
  );

  const urgentCount = useMemo(() => {
    const now = new Date();
    return (
      getOverdueAssignments(assignments, now).length +
      getDueWithin24hAssignments(assignments, now).length
    );
  }, [assignments]);

  const handleNavigate = (tab: NavTab, options?: { noteSubject?: string; testId?: string }) => {
    if (tab === 'notes') {
      setNoteSubjectFilter(options?.noteSubject);
      setNoteTestFilter(options?.testId);
    }
    setActiveTab(tab);
  };

  if (isAuthLoading) {
    return (
      <div className="min-h-screen bg-[#09090f] flex flex-col items-center justify-center gap-3 text-zinc-300">
        <div className="h-11 w-11 rounded-2xl bg-violet-600/20 border border-violet-500/40 flex items-center justify-center text-violet-300">
          <Sparkles className="w-5 h-5 animate-pulse" />
        </div>
        <p className="text-sm">Checking your Velora session...</p>
      </div>
    );
  }

  if (authMode === 'signed-out' || isRecoveryMode) {
    return <AuthScreen />;
  }

  return (
    <AppShell activeTab={activeTab} onSelectTab={setActiveTab} urgentCount={urgentCount}>
      {isDataLoading ? (
        <div className="rounded-3xl bg-[#11111a] border border-zinc-800/80 p-12 flex flex-col items-center justify-center gap-3 text-zinc-400">
          <Loader2 className="w-7 h-7 text-violet-400 animate-spin" />
          <p className="text-sm">Loading your private study workspace...</p>
        </div>
      ) : (
        <>
          {activeTab === 'dashboard' && (
            <DashboardView
              onNavigate={handleNavigate}
              subjects={subjects}
              notificationPermission={notifications.permission}
              onRequestNotificationPermission={notifications.requestPermission}
              timer={timer}
            />
          )}
          {activeTab === 'assignments' && (
            <AssignmentsView
              subjects={subjects}
              notificationPermission={notifications.permission}
              onRequestNotificationPermission={notifications.requestPermission}
            />
          )}
          {activeTab === 'schedule' && <ScheduleTestsView subjects={fixedSevenSubjects} />}
          {activeTab === 'notes' && (
            <NotesSyllabusView
              subjects={fixedSevenSubjects}
              initialSubjectFilter={noteSubjectFilter}
              initialTestFilter={noteTestFilter}
            />
          )}
          {activeTab === 'focus' && <FocusRoutineView subjects={subjects} timer={timer} />}
          {activeTab === 'opportunities' && <OpportunitiesView onNavigate={handleNavigate} />}
        </>
      )}
    </AppShell>
  );
}

export default function App() {
  useEffect(() => attachInteractive3D(), []);

  return (
    <ErrorBoundary>
      <AppDataProvider>
        <VeloraWorkspace />
      </AppDataProvider>
    </ErrorBoundary>
  );
}
