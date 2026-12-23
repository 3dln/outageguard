import Foundation
import OutageGuardCore

public struct PmsetService: Sendable {
    public init() {}

    public func currentSchedule() throws -> PmsetScheduleSnapshot {
        let result = try ProcessRunner.run("/usr/bin/pmset", arguments: ["-g", "sched"])
        return PmsetScheduleParser.parse(result.stdout + result.stderr)
    }

    public func apply(plan: ShutdownPlan) throws {
        let command = ScheduleCalculator.pmsetRepeatCommand(plan: plan)
        try PrivilegedExecutor.runPmset(command)
    }

    public func cancel() throws {
        try PrivilegedExecutor.runPmset(ScheduleCalculator.pmsetCancelCommand())
    }

    public func preview(plan: ShutdownPlan) -> String {
        ScheduleCalculator.pmsetRepeatCommand(plan: plan)
    }
}
