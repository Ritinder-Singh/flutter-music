import Testing
@testable import PixelPod

@MainActor
struct SyncViewModelTests {
    @Test func loadPopulatesStatus() async {
        let mock = MockAPIClient()
        mock.syncStatusToReturn = SyncStatus(status: "idle", ipodConnected: true)
        let vm = SyncViewModel(client: mock)
        await vm.load()
        #expect(vm.status.ipodConnected == true)
        #expect(vm.status.status == "idle")
        #expect(vm.error == nil)
    }

    @Test func startSyncSetsRunningState() async {
        let mock = MockAPIClient()
        mock.syncStatusToReturn = SyncStatus(status: "running", ipodConnected: true)
        let vm = SyncViewModel(client: mock)
        await vm.startSync()
        #expect(mock.didCallStartSync)
    }

    @Test func cancelSyncCallsAPI() async {
        let mock = MockAPIClient()
        let vm = SyncViewModel(client: mock)
        await vm.cancelSync()
        #expect(mock.didCallCancelSync)
        #expect(vm.status.status == "idle")
    }

    @Test func loadSetsErrorOnFailure() async {
        let mock = MockAPIClient()
        mock.errorToThrow = APIError.serverUnreachable
        let vm = SyncViewModel(client: mock)
        await vm.load()
        #expect(vm.error != nil)
    }
}
