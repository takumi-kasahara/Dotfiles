@{
  RootModule        = 'Rules.psm1'
  ModuleVersion     = '1.0.0'
  Author            = 'Kasahara Takumi'
  Description       = 'A collection of custom PSScriptAnalyzer rules.'
  FunctionsToExport = @(
    'Measure-AvoidJoinPathWithoutPipeline'
    'Measure-AvoidNewObject'
    'Measure-AvoidPositionalParameter'
    'Measure-AvoidStringConcatenation'
    'Measure-AvoidUnescapedWildcardPipelineInput'
    'Measure-PreferGetUnresolvedProviderPathFromPSPath'
    'Measure-PreferOutFile'
    'Measure-RequireCmdletBinding'
    'Measure-RequireParameterType'
    'Measure-RequireSelectObjectWait'
  )
}
