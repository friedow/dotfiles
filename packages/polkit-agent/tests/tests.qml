import QtQuick
import Quickshell

// Runs the test suites and exits with status 1 if a test failed. The check polkit-agent-tests runs it, see default.nix.
ShellRoot {
    id: runner

    property int passed: 0
    property int failed: 0

    function test(name, body) {
        try {
            body();
            passed++;
            console.info(`PASS ${name}`);
        } catch (error) {
            failed++;
            console.error(`FAIL ${name}: ${error.message}`);
        }
    }

    function compare(actual, expected) {
        const actualJson = JSON.stringify(sortKeys(actual));
        const expectedJson = JSON.stringify(sortKeys(expected));
        if (actualJson !== expectedJson)
            throw new Error(`expected ${expectedJson}, got ${actualJson}`);
    }

    // so that compare() ignores the order of object keys
    function sortKeys(value) {
        if (Array.isArray(value))
            return value.map(sortKeys);
        if (value === null || typeof value !== "object")
            return value;
        const sorted = {};
        for (const key of Object.keys(value).sort())
            sorted[key] = sortKeys(value[key]);
        return sorted;
    }

    function run() {
        for (const suite of [commandLineTests, requesterLookupTests, authPromptTests])
            suite.run(runner);
        console.info(`${passed} passed, ${failed} failed`);
        Qt.exit(failed === 0 ? 0 : 1);
    }

    CommandLineTests {
        id: commandLineTests
    }

    RequesterLookupTests {
        id: requesterLookupTests
    }

    AuthPromptTests {
        id: authPromptTests
    }

    // RequesterLookupTests need the desktop entries, which load asynchronously
    Timer {
        readonly property int timeout: 5000
        property int waited: 0

        interval: 50
        repeat: true
        running: true
        onTriggered: {
            waited += interval;
            if (DesktopEntries.applications.values.length === 0 && waited < timeout)
                return;
            stop();
            runner.run();
        }
    }
}
