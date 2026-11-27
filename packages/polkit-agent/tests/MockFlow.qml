import QtQuick

// The part of AuthFlow that AuthPrompt uses, recording what the prompt does with it.
QtObject {
    property bool isResponseRequired: false
    property bool responseVisible: false
    property string inputPrompt: "Password: "
    property string message: ""
    property bool failed: false
    property bool supplementaryIsError: false
    property string supplementaryMessage: ""
    property var details: ({})

    // the responses passed to submit()
    property var submitted: []
    property bool cancelled: false

    signal authenticationFailed

    function submit(response) {
        submitted = submitted.concat([response]);
    }

    function cancelAuthenticationRequest() {
        cancelled = true;
    }
}
