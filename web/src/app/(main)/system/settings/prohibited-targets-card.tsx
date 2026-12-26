"use client";

import * as React from "react";

import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { ShieldAlertIcon } from "lucide-react";
import { toast } from "sonner";

import {
  AlertDialog,
  AlertDialogAction,
  AlertDialogCancel,
  AlertDialogContent,
  AlertDialogDescription,
  AlertDialogFooter,
  AlertDialogHeader,
  AlertDialogTitle,
} from "@/components/ui/alert-dialog";
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";
import { Label } from "@/components/ui/label";
import { Switch } from "@/components/ui/switch";
import { t } from "@/i18n";
import { api } from "@/lib/api";
import { writeQueryData } from "@/lib/query/client";
import { queryKeys } from "@/lib/query/keys";

// ProhibitedTargetsCard toggles the code-owned sensitive-target compliance red
// line injected into agent system prompts. Turning it off requires explicit
// confirmation.
export function ProhibitedTargetsCard() {
  const queryClient = useQueryClient();
  const [confirmDisable, setConfirmDisable] = React.useState(false);
  const settings = useQuery({ queryKey: queryKeys.settings(), queryFn: api.settings });
  const enabled = settings.data?.prohibited_targets_enabled ?? true;

  const save = useMutation({
    mutationFn: (value: boolean) => api.setSettings({ prohibited_targets_enabled: value }),
    onSuccess: (next, value) => {
      void writeQueryData(queryClient, queryKeys.settings(), next);
      toast.success(
        value ? t("Enabled sensitive-target compliance red line") : t("Disabled sensitive-target compliance red line"),
      );
    },
    onError: (e: Error) => toast.error(t("Save failed: {error}", { error: e.message })),
  });

  const onToggle = (next: boolean) => {
    if (!next) {
      setConfirmDisable(true);
      return;
    }
    save.mutate(true);
  };

  return (
    <>
      <Card className="mb-4 break-inside-avoid md:mb-6">
        <CardHeader>
          <CardTitle className="flex items-center gap-2 text-base">
            <ShieldAlertIcon className="size-4" />
            {t("Sensitive-target compliance red line")}
          </CardTitle>
          <CardDescription>
            {t(
              "Enabled by default. Appends a code-owned red line to agent system prompts blocking unauthorized scanning of government, military, education, critical infrastructure, healthcare, and financial targets. Applies immediately to the next prompt render.",
            )}
          </CardDescription>
        </CardHeader>
        <CardContent className="flex items-center justify-between gap-4">
          <Label htmlFor="prohibited-targets" className="text-sm font-normal text-muted-foreground">
            {enabled ? t("Compliance red line · On") : t("Compliance red line · Off")}
          </Label>
          <Switch
            id="prohibited-targets"
            checked={enabled}
            disabled={!settings.isSuccess || save.isPending}
            onCheckedChange={onToggle}
          />
        </CardContent>
      </Card>

      <AlertDialog open={confirmDisable} onOpenChange={setConfirmDisable}>
        <AlertDialogContent>
          <AlertDialogHeader>
            <AlertDialogTitle>{t("Disable sensitive-target compliance red line?")}</AlertDialogTitle>
            <AlertDialogDescription>
              {t(
                "Only disable this switch when you hold explicit written authorization for every target in scope. You are solely responsible for ensuring all testing complies with applicable laws and authorization boundaries.",
              )}
            </AlertDialogDescription>
          </AlertDialogHeader>
          <AlertDialogFooter>
            <AlertDialogCancel>{t("Cancel")}</AlertDialogCancel>
            <AlertDialogAction
              onClick={() => {
                setConfirmDisable(false);
                save.mutate(false);
              }}
            >
              {t("Confirm disable")}
            </AlertDialogAction>
          </AlertDialogFooter>
        </AlertDialogContent>
      </AlertDialog>
    </>
  );
}
