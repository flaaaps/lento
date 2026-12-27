#!/bin/zsh
# Saves a screenshot of every screen.   Scripts/tour.sh <folder> [de|en] [extra launch arguments separated by |]
# Environment: DEVICE (simulator name). Needs `Scripts/build.sh build-for-testing` first.
folder="${1:?folder for the screenshots}"
mkdir -p "$folder"
export TEST_RUNNER_LENTO_SCREENS="${folder:A}" TEST_RUNNER_LENTO_LANGUAGE="${2:-de}" TEST_RUNNER_LENTO_ARGUMENTS="$3"
exec "${0:A:h}/test.sh" ui ScreenTour
