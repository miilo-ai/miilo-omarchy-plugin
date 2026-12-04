import QtQuick
import QtTest
import Quickshell
import "../../ui/components/intake" as Intake
import "../../ui/components/intake/IntakeState.js" as State
Item {
    Intake.InboxController { id: controller; program: Quickshell.env("MIILO_INTAKE_TEST_CLI") }
    TestCase {
        name: "MiiloInboxRuntime"
        when: true
        onCompletedChanged: if (completed) console.log(qtest_results.failCount === 0 ? "MIILO_INBOX_RUNTIME_OK" : "MIILO_INBOX_RUNTIME_FAILED")
        function test_real_socket_read_decision_and_refresh() {
            controller.handoffConfirmation = Quickshell.env("MIILO_INTAKE_TEST_MODE") || "click";
            controller.transport = "socket";
            controller.socketFile = Quickshell.env("MIILO_INTAKE_TEST_SOCKET");
            controller.active = true;
            tryVerify(() => !controller.stale && controller.items.length === 1, 15000);
            const item = controller.items[0];
            compare(item.title, "Synthetic incoming task");
            verify(State.workContext(item) !== null);
            compare(item.extensions["io.miilo.intake"].decision, "pending");
            verify(controller.receiveText("I'm handling synthetic-task", "voice"));
            tryVerify(() => !controller.stale && controller.items[0].extensions["io.miilo.intake.work"].owner === "manual", 15000);
            compare(controller.items[0].extensions["io.miilo.intake"].execution, "not_started");
            compare(State.label(controller.items[0]), "You’re handling this");
            compare(controller.items[0].extensions["io.miilo.intake"].jobId, null);
            verify(!State.available(controller.items[0], "accept"));
            verify(controller.receiveText("release synthetic-task", "manual"));
            tryVerify(() => !controller.stale && controller.items[0].extensions["io.miilo.intake.work"].owner === "unclaimed", 15000);
            verify(controller.receiveText("I'm handling synthetic-task", "manual"));
            tryVerify(() => !controller.stale && controller.items[0].extensions["io.miilo.intake.work"].owner === "manual", 15000);
            verify(controller.receiveText("hand synthetic-task to factory", "voice"));
            if (controller.handoffMode !== "direct") {
                verify(controller.isPendingHandoff(controller.items[0]));
                compare(controller.items[0].extensions["io.miilo.intake"].decision, "pending");
                compare(controller.items[0].extensions["io.miilo.intake"].jobId, null);
                if (controller.handoffMode === "click") controller.confirmHandoff("manual");
                else verify(controller.receiveText("confirm handoff synthetic-task", "voice"));
            }
            tryVerify(() => !controller.stale && controller.items[0].extensions["io.miilo.intake"].decision === "accepted", 15000);
            compare(controller.items[0].extensions["io.miilo.intake"].execution, "queued");
            compare(controller.items[0].providerState, "queued_awaiting_executor");
            compare(controller.retryArguments.length, 0);
            compare(controller.error, "");
            const serial = controller.serial;
            const job = controller.items[0].extensions["io.miilo.intake"].jobId;
            verify(controller.receiveText("confirm handoff synthetic-task", "voice"));
            compare(controller.serial, serial);
            compare(controller.items[0].extensions["io.miilo.intake"].jobId, job);
            console.log("HANDOFF_RUNTIME_MODE", controller.handoffMode, "passed");
            controller.active = false;
        }
    }
}
