require 'graphql/client'
require 'graphql/client/http'

class TimdexSearch < TimdexBase
  TUNING_FIELDS = Enhancer::TUNING_PARAMS.map { |key| key.to_s.camelize(:lower) }.freeze

  def self.base_query(tuning: false)
    fields = tuning ? TUNING_FIELDS : []
    TimdexBase::Client.parse <<-GRAPHQL
    query(
      $q: String
      $citation: String
      $contributors: String
      $fundingInformation: String
      $identifiers: String
      $locations: String
      $subjects: String
      $title: String
      $index: String
      $from: String
      $booleanType: String
      $queryMode: String
      $fulltext: Boolean
      $perPage: Int
      $accessToFilesFilter: [String!]
      $contentTypeFilter: [String!]
      $contributorsFilter: [String!]
      $formatFilter: [String!]
      $languagesFilter: [String!]
      $literaryFormFilter: String
      $placesFilter: [String!]
      $sourceFilter: [String!]
      $subjectsFilter: [String!]
      $useGlobalScoring: Boolean
      #{fields.map { |name| "$#{name}: #{name == 'multiMatchType' ? 'String' : 'Boolean'}" }.join("\n")}
      $semanticDropBoostThreshold: Float
      $semanticMustBoostThreshold: Float
      $semanticShortQueryMaxTokens: Int
    ) {
      search(
        searchterm: $q
        citation: $citation
        contributors: $contributors
        fundingInformation: $fundingInformation
        identifiers: $identifiers
        locations: $locations
        subjects: $subjects
        title: $title
        index: $index
        from: $from
        booleanType: $booleanType
        queryMode: $queryMode
        fulltext: $fulltext
        perPage: $perPage
        accessToFilesFilter: $accessToFilesFilter
        contentTypeFilter: $contentTypeFilter
        contributorsFilter: $contributorsFilter
        formatFilter: $formatFilter
        languagesFilter: $languagesFilter
        literaryFormFilter: $literaryFormFilter
        placesFilter: $placesFilter
        sourceFilter: $sourceFilter
        subjectsFilter: $subjectsFilter
        useGlobalScoring: $useGlobalScoring
        #{fields.map { |name| "#{name}: $#{name}" }.join("\n")}
        tuningParametersInput: {
          dropBoostThreshold: $semanticDropBoostThreshold
          mustBoostThreshold: $semanticMustBoostThreshold
          shortQueryMaxTokens: $semanticShortQueryMaxTokens
        }
      ) {
        hits
        records {
          timdexRecordId
          identifiers {
            kind
            value
          }
          title
          source
          contentType
          contributors {
            kind
            value
          }
          publicationInformation
          dates {
            kind
            value
            range {
              gte
              lte
            }
          }
          links {
            kind
            restrictions
            text
            url
          }
          notes {
            kind
            value
          }
          highlight {
            matchedField
            matchedPhrases
          }
          provider
          rights {
            kind
            description
            uri
          }
          score
          sourceLink
          summary
          subjects {
            kind
            value
          }
          citation
        }
        aggregations {
          accessToFiles {
            key
            docCount
          }
          contentType {
            key
            docCount
          }
          contributors {
            key
            docCount
          }
          format {
            key
            docCount
          }
          languages {
            key
            docCount
          }
          literaryForm {
            key
            docCount
          }
          places {
            key
            docCount
          }
          source {
            key
            docCount
          }
          subjects {
            key
            docCount
          }
        }
      }
    }
    GRAPHQL
  end

  BaseQuery = base_query
  TunedQuery = base_query(tuning: true)

  def self.for_variables(variables)
    TUNING_FIELDS.any? { |field| variables.key?(field) } ? TunedQuery : BaseQuery
  end

  GeoboxQuery = TimdexBase::Client.parse <<-GRAPHQL
    query(
      $q: String
      $citation: String
      $contributors: String
      $fundingInformation: String
      $identifiers: String
      $locations: String
      $subjects: String
      $title: String
      $index: String
      $from: String
      $booleanType: String
      $geoboxMinLatitude: Float!
      $geoboxMinLongitude: Float!
      $geoboxMaxLatitude: Float!
      $geoboxMaxLongitude: Float!
      $accessToFilesFilter: [String!]
      $contentTypeFilter: [String!]
      $contributorsFilter: [String!]
      $formatFilter: [String!]
      $languagesFilter: [String!]
      $literaryFormFilter: String
      $sourceFilter: [String!]
      $subjectsFilter: [String!]
      $useGlobalScoring: Boolean
    ) {
      search(
        searchterm: $q
        citation: $citation
        contributors: $contributors
        fundingInformation: $fundingInformation
        identifiers: $identifiers
        locations: $locations
        subjects: $subjects
        title: $title
        index: $index
        from: $from
        booleanType: $booleanType
        useGlobalScoring: $useGlobalScoring
        geobox: {
          minLongitude: $geoboxMinLongitude,
          minLatitude: $geoboxMinLatitude,
          maxLongitude: $geoboxMaxLongitude,
          maxLatitude: $geoboxMaxLatitude
        }
        accessToFilesFilter: $accessToFilesFilter
        contentTypeFilter: $contentTypeFilter
        contributorsFilter: $contributorsFilter
        formatFilter: $formatFilter
        languagesFilter: $languagesFilter
        literaryFormFilter: $literaryFormFilter
        sourceFilter: $sourceFilter
        subjectsFilter: $subjectsFilter
      ) {
        hits
        records {
          timdexRecordId
          title
          source
          contentType
          contributors {
            kind
            value
          }
          publicationInformation
          dates {
            kind
            value
          }
          links {
            kind
            restrictions
            text
            url
          }
          notes {
            kind
            value
          }
          highlight {
            matchedField
            matchedPhrases
          }
          provider
          rights {
            kind
            description
            uri
          }
          sourceLink
          summary
        }
        aggregations {
          accessToFiles {
            key
            docCount
          }
          contentType {
            key
            docCount
          }
          contributors {
            key
            docCount
          }
          format {
            key
            docCount
          }
          languages {
            key
            docCount
          }
          literaryForm {
            key
            docCount
          }
          source {
            key
            docCount
          }
          subjects {
            key
            docCount
          }
        }
      }
    }
  GRAPHQL

  GeodistanceQuery = TimdexBase::Client.parse <<-GRAPHQL
    query(
      $q: String
      $citation: String
      $contributors: String
      $fundingInformation: String
      $identifiers: String
      $locations: String
      $subjects: String
      $title: String
      $index: String
      $from: String
      $booleanType: String
      $accessToFilesFilter: [String!]
      $geodistanceDistance: String!
      $geodistanceLatitude: Float!
      $geodistanceLongitude: Float!
      $contentTypeFilter: [String!]
      $contributorsFilter: [String!]
      $formatFilter: [String!]
      $languagesFilter: [String!]
      $literaryFormFilter: String
      $sourceFilter: [String!]
      $subjectsFilter: [String!]
      $useGlobalScoring: Boolean
    ) {
      search(
        searchterm: $q
        citation: $citation
        contributors: $contributors
        fundingInformation: $fundingInformation
        identifiers: $identifiers
        locations: $locations
        subjects: $subjects
        title: $title
        index: $index
        from: $from
        booleanType: $booleanType
        useGlobalScoring: $useGlobalScoring
        geodistance: {
          distance: $geodistanceDistance,
          latitude: $geodistanceLatitude,
          longitude: $geodistanceLongitude
        }
        accessToFilesFilter: $accessToFilesFilter
        contentTypeFilter: $contentTypeFilter
        contributorsFilter: $contributorsFilter
        formatFilter: $formatFilter
        languagesFilter: $languagesFilter
        literaryFormFilter: $literaryFormFilter
        sourceFilter: $sourceFilter
        subjectsFilter: $subjectsFilter
      ) {
        hits
        records {
          timdexRecordId
          title
          source
          contentType
          contributors {
            kind
            value
          }
          publicationInformation
          dates {
            kind
            value
          }
          links {
            kind
            restrictions
            text
            url
          }
          notes {
            kind
            value
          }
          highlight {
            matchedField
            matchedPhrases
          }
          provider
          rights {
            kind
            description
            uri
          }
          sourceLink
          summary
        }
        aggregations {
          accessToFiles {
            key
            docCount
          }
          contentType {
            key
            docCount
          }
          contributors {
            key
            docCount
          }
          format {
            key
            docCount
          }
          languages {
            key
            docCount
          }
          literaryForm {
            key
            docCount
          }
          source {
            key
            docCount
          }
          subjects {
            key
            docCount
          }
        }
      }
    }
  GRAPHQL

  AllQuery = TimdexBase::Client.parse <<-GRAPHQL
    query(
      $q: String
      $citation: String
      $contributors: String
      $fundingInformation: String
      $identifiers: String
      $locations: String
      $subjects: String
      $title: String
      $index: String
      $from: String
      $booleanType: String
      $accessToFilesFilter: [String!]
      $geodistanceDistance: String!
      $geodistanceLatitude: Float!
      $geodistanceLongitude: Float!
      $geoboxMinLatitude: Float!
      $geoboxMinLongitude: Float!
      $geoboxMaxLatitude: Float!
      $geoboxMaxLongitude: Float!
      $contentTypeFilter: [String!]
      $contributorsFilter: [String!]
      $formatFilter: [String!]
      $languagesFilter: [String!]
      $literaryFormFilter: String
      $sourceFilter: [String!]
      $subjectsFilter: [String!]
      $useGlobalScoring: Boolean
    ) {
      search(
        searchterm: $q
        citation: $citation
        contributors: $contributors
        fundingInformation: $fundingInformation
        identifiers: $identifiers
        locations: $locations
        subjects: $subjects
        title: $title
        index: $index
        from: $from
        booleanType: $booleanType
        geodistance: {
          distance: $geodistanceDistance,
          latitude: $geodistanceLatitude,
          longitude: $geodistanceLongitude
        }
        geobox: {
          minLongitude: $geoboxMinLongitude,
          minLatitude: $geoboxMinLatitude,
          maxLongitude: $geoboxMaxLongitude,
          maxLatitude: $geoboxMaxLatitude
        }
        accessToFilesFilter: $accessToFilesFilter
        contentTypeFilter: $contentTypeFilter
        contributorsFilter: $contributorsFilter
        formatFilter: $formatFilter
        languagesFilter: $languagesFilter
        literaryFormFilter: $literaryFormFilter
        sourceFilter: $sourceFilter
        subjectsFilter: $subjectsFilter
        useGlobalScoring: $useGlobalScoring
      ) {
        hits
        records {
          timdexRecordId
          title
          source
          contentType
          contributors {
            kind
            value
          }
          publicationInformation
          dates {
            kind
            value
          }
          links {
            kind
            restrictions
            text
            url
          }
          notes {
            kind
            value
          }
          highlight {
            matchedField
            matchedPhrases
          }
          provider
          rights {
            kind
            description
            uri
          }
          sourceLink
          summary
        }
        aggregations {
          accessToFiles {
            key
            docCount
          }
          contentType {
            key
            docCount
          }
          contributors {
            key
            docCount
          }
          format {
            key
            docCount
          }
          languages {
            key
            docCount
          }
          literaryForm {
            key
            docCount
          }
          source {
            key
            docCount
          }
          subjects {
            key
            docCount
          }
        }
      }
    }
  GRAPHQL
end
