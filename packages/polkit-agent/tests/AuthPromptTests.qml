import QtQuick
import Quickshell

Scope {
    function run(t) {
        // a prompt for a mock flow with the given properties
        const create = properties => promptComponent.createObject(null, {
                flow: flowComponent.createObject(null, properties)
            });
        const touchCue = "Please touch the FIDO authenticator.";

        t.test("waits for a password when PAM asks for one", () => {
            const prompt = create({
                isResponseRequired: true
            });
            t.compare(prompt.awaiting, "password");
            t.compare(prompt.hint, "Type your password to allow this.");
        });

        t.test("waits for a touch when pam_u2f sends its cue", () => {
            const prompt = create({
                supplementaryMessage: touchCue
            });
            t.compare(prompt.awaiting, "touch");
            t.compare(prompt.hint, "Touch your YubiKey to allow this.");
        });

        t.test("a password request takes precedence over the cue", () => {
            const prompt = create({
                isResponseRequired: true,
                supplementaryMessage: touchCue
            });
            t.compare(prompt.awaiting, "password");
        });

        t.test("an error with the cue's text shows as an error", () => {
            const prompt = create({
                supplementaryMessage: touchCue,
                supplementaryIsError: true
            });
            t.compare(prompt.awaiting, "");
            t.compare(prompt.errorMessage, touchCue);
        });

        t.test("submits the password only when PAM asks for one", () => {
            const prompt = create({});
            prompt.submit();
            t.compare(prompt.flow.submitted, []);
            t.compare(prompt.submitting, false);

            prompt.flow.isResponseRequired = true;
            prompt.submit();
            t.compare(prompt.flow.submitted, [""]);
        });

        t.test("keeps waiting for the password while PAM verifies it", () => {
            const prompt = create({
                isResponseRequired: true
            });
            prompt.submit();
            prompt.flow.isResponseRequired = false;
            t.compare(prompt.awaiting, "password");
        });

        t.test("a failed attempt ends the verification", () => {
            const prompt = create({
                isResponseRequired: true
            });
            prompt.submit();
            prompt.flow.isResponseRequired = false;
            prompt.flow.authenticationFailed();
            t.compare(prompt.awaiting, "");
        });

        t.test("PAM asking again ends the verification", () => {
            const prompt = create({
                isResponseRequired: true
            });
            prompt.submit();
            prompt.flow.isResponseRequired = false;
            prompt.flow.isResponseRequired = true;
            t.compare(prompt.submitting, false);
        });

        t.test("a queued request replacing the flow ends the verification", () => {
            const prompt = create({
                isResponseRequired: true
            });
            prompt.submit();
            prompt.flow.isResponseRequired = false;
            prompt.flow = flowComponent.createObject(null);
            t.compare(prompt.awaiting, "");
        });

        t.test("shows PAM's error rather than the failure", () => {
            const prompt = create({
                failed: true
            });
            t.compare(prompt.errorMessage, "Authentication failed");

            prompt.flow.supplementaryIsError = true;
            prompt.flow.supplementaryMessage = "Wrong PIN";
            t.compare(prompt.errorMessage, "Wrong PIN");
        });

        t.test("describes the command of pkexec or sudo, otherwise shows polkit's message", () => {
            const prompt = create({
                message: "Mount <disk>"
            });
            t.compare(prompt.description, "Mount &lt;disk&gt;");

            prompt.requester = {
                name: "bash",
                icon: "",
                launch: {
                    command: ["ls"],
                    user: "root"
                }
            };
            t.compare(prompt.description, "Wants to run <b>ls</b> as the super user.");
        });

        t.test("cancel cancels the request", () => {
            const prompt = create({});
            prompt.cancel();
            t.compare(prompt.flow.cancelled, true);
        });

        t.test("a null flow, after the last request ended, shows nothing", () => {
            const prompt = promptComponent.createObject(null, {
                flow: null
            });
            t.compare([prompt.awaiting, prompt.description, prompt.errorMessage], ["", "", ""]);
            prompt.submit();
            prompt.cancel();
        });
    }

    Component {
        id: flowComponent

        MockFlow {}
    }

    Component {
        id: promptComponent

        AuthPrompt {}
    }
}
