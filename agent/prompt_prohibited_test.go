package agent

import (
	"strings"
	"testing"
)

func TestRenderSystemProhibitedTargetsToggle(t *testing.T) {
	t.Cleanup(func() { SetProhibitedTargetsEnabled(nil) })

	SetProhibitedTargetsEnabled(func() bool { return true })
	on := renderSystem("worker", "BASE {{.WorkerName}}", WorkerVars{WorkerName: "w1"})
	if !strings.Contains(on, "Prohibited Targets (Compliance Red Line)") {
		t.Fatalf("expected compliance block when enabled, got %q", on)
	}

	SetProhibitedTargetsEnabled(func() bool { return false })
	off := renderSystem("worker", "BASE {{.WorkerName}}", WorkerVars{WorkerName: "w1"})
	if strings.Contains(off, "Prohibited Targets") {
		t.Fatalf("expected no compliance block when disabled, got %q", off)
	}
	if off != "BASE w1" {
		t.Fatalf("unexpected rendered prompt when disabled: %q", off)
	}
}
