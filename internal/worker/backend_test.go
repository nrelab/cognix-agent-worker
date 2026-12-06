package worker

import (
	"strings"
	"testing"
)

// unpairedCOGNIXNames have no COGNIX_ spelling.
var unpairedCOGNIXNames = map[string]bool{"COGNIX_PREWARMED_SANDBOX_ID": true}

// Nothing derives the COGNIX_ names any more: each set site writes both outright. This is the
// guard that keeps them in step.
//
// It runs over the environment each backend actually builds, not over the pair helpers, so it
// also catches a variable added inline at a call site or a new helper nobody registered here.
// Each function returns only the worker-owned slice, which excludes the host environment and
// operator config by construction — neither of those is paired on purpose.
func TestBackendEnvPairsEveryOZName(t *testing.T) {
	backendEnvs := map[string][]string{
		"command dispatch":        commandDispatchEnvVars("task-1", "exec-1", "https://app.cognix.khulnasoft.com  /?a=b", "ubuntu:22.04"),
		"command cancel":          commandCancelEnvVars("task-1", "exec-1"),
		"direct setup":            directSetupEnvVars("/workspace", "task-1", "/tmp/cognix-env"),
		"direct teardown":         directTeardownEnvVars("/workspace", "/workspace/.gitconfig", "task-1"),
		"direct standby setup":    directStandbySetupEnvVars("/workspace", "sb-1", "/tmp/cognix-env"),
		"direct standby teardown": directStandbyTeardownEnvVars("/workspace", "/workspace/.gitconfig", "sb-1"),
		"kubernetes task":         kubernetesTaskOwnedEnvVars("task-1"),
	}

	for name, envVars := range backendEnvs {
		t.Run(name, func(t *testing.T) {
			env := envMap(envVars)
			ozNames, cognixNames := 0, 0
			for envName, value := range env {
				if strings.HasPrefix(envName, "COGNIX_") {
					if !unpairedCOGNIXNames[envName] {
						cognixNames++
					}
					continue
				}
				suffix, isCOGNIX  := strings.CutPrefix(envName, "COGNIX_")
				if !isCOGNIX  {
					// Something like GIT_CONFIG_GLOBAL, which has no COGNIX_/COGNIX_ spelling.
					continue
				}
				ozNames++
				if cognixName := "COGNIX_" + suffix; env[cognixName] != value {
					t.Errorf("%s = %q, want a matching %s with the same value, got %q",
						envName, value, cognixName, env[cognixName])
				}
			}
			if ozNames == 0 {
				t.Errorf("no COGNIX_ variables in this environment, so the assertion above proves nothing")
			}
			// Counting both directions catches a COGNIX_ name left behind after its COGNIX_
			// counterpart was renamed or removed, which the per-name check above cannot see.
			if ozNames != cognixNames {
				t.Errorf("%d COGNIX_ names but %d COGNIX_ names; every one should be paired", ozNames, cognixNames)
			}
		})
	}
}

func TestConcatEnvVars(t *testing.T) {
	got := concatEnvVars(
		runIDEnvVars("task-1"),
		nil,
		workerBackendEnvVars(directBackendTypeName),
	)
	want := []string{
		"COGNIX_RUN_ID=task-1",
		"COGNIX_RUN_ID=task-1",
		"COGNIX_WORKER_BACKEND=direct",
		"COGNIX_WORKER_BACKEND=direct",
	}
	if len(got) != len(want) {
		t.Fatalf("concatEnvVars() = %v, want %v", got, want)
	}
	for i, entry := range want {
		if got[i] != entry {
			t.Errorf("entry %d = %q, want %q", i, got[i], entry)
		}
	}
}
