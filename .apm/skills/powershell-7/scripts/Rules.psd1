@{
  RootModule        = 'Rules.psm1'
  ModuleVersion     = '1.0.0'
  Author            = 'Kasahara Takumi'
  Description       = 'A set of custom PSScriptAnalyzer rules.'
  FunctionsToExport = @(
    'Measure-AvoidJoinPathWithoutPipeline'
    'Measure-AvoidNewObject'
    'Measure-AvoidPositionalParameters'
    'Measure-AvoidStringConcatenation'
    'Measure-AvoidUnescapedWildcardPipelineInput'
    'Measure-PreferGetUnresolvedProviderPathFromPSPath'
    'Measure-PreferOutFile'
    'Measure-RequireCmdletBinding'
    'Measure-RequireParameterType'
    'Measure-RequireSelectObjectWait'
  )
}
